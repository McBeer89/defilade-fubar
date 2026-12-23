//! Defilade mod loader.
//!
//! This DLL stands in for the game's Sentry plugin, `libsentry.windows.release.x86_64.dll`.
//! The engine calls our `sentry_gdextension_init`. We load the real Sentry DLL, which
//! the installer renamed to `libsentry.windows.release.x86_64.orig.dll`, from our own folder
//! and start it through us, so everything Sentry gives the game keeps working. On top we add:
//!
//! 1. **No crash reports while modded.** Before Sentry starts, we blank its report address
//!    (DSN) and its auto start. When Sentry registers `SentrySDK.init`, we swap in a stand-in
//!    that refuses, so game code can't start it either: a start from code can send a report
//!    within its first frame. As guards, we close Sentry if it is running right after its own
//!    start-up, again once the scene tree exists, and then every 30 frames.
//! 2. **Our scripts.** Once the scene tree exists (Godot 4.5's main-loop startup callback), we
//!    load each script in `SCRIPTS` that is there, and add it under the root, where an
//!    autoload would sit. With no files there, the loader only does step 1.
//! 3. **Log lines** in the game's log, tagged `[modloader]`.
//!
//! Only the engine's C interface is used (no godot-rust). Engine methods are called by name
//! through `variant_call`, so they don't depend on method hashes. The one exception is the
//! engine's `print` function, which the interface only hands out by name plus a signature hash
//! (`PRINT_HASH`, from 4.7.1). If the game's engine fork ever changes that hash, the normal
//! `[modloader]` lines can't be shown: the loader then says so in one error line, and its
//! error lines still show, since they go through `print_error`, which needs no hash.

use std::ffi::{CStr, CString, OsString, c_char, c_void};
use std::mem::{MaybeUninit, transmute, transmute_copy};
use std::os::windows::ffi::{OsStrExt, OsStringExt};
use std::panic::{AssertUnwindSafe, catch_unwind};
use std::path::PathBuf;
use std::ptr::{null, null_mut};
use std::sync::atomic::{AtomicBool, AtomicU64, AtomicUsize, Ordering};
use std::sync::{Mutex, MutexGuard, OnceLock};

const VERSION: &str = env!("CARGO_PKG_VERSION");

/// The real Sentry DLL, renamed by the installer, in the same folder as this DLL.
const ORIGINAL_DLL: &str = "libsentry.windows.release.x86_64.orig.dll";
/// The entry point the game's Sentry plugin declares, and so the one we must export.
const ORIGINAL_ENTRY: &CStr = c"sentry_gdextension_init";

/// The scripts the loader adds to the game, in this order, and the node name each one gets.
const SCRIPTS: &[(&str, &str)] = &[
    ("user://mods/fubar/fubarfor.gd", "DefiladeFubarfor"),
];

/// How often to check that Sentry is still closed.
const SENTRY_CHECK_EVERY_FRAMES: u64 = 30;

/// Hash of the engine's `print` utility function (from 4.7.1's extension_api.json).
const PRINT_HASH: i64 = 2648703342;

/// Marker the install scripts look for, to tell this DLL from the game's own Sentry DLL.
#[unsafe(no_mangle)]
pub static DEFILADE_MODLOADER: [u8; 31] = *b"DEFILADE-MODLOADER-SENTRY-PROXY";

// --- The engine's C interface (gdextension_interface.h, Godot 4.7.1) ---

const LEVEL_CORE: i32 = 0;
const LEVEL_SERVERS: i32 = 1;
const LEVEL_SCENE: i32 = 2;

const TYPE_BOOL: i32 = 1;
const TYPE_STRING: i32 = 4;
const TYPE_STRING_NAME: i32 = 21;
const TYPE_OBJECT: i32 = 24;

type GetProcAddress = unsafe extern "C" fn(*const c_char) -> *const c_void;
type InitFunction = unsafe extern "C" fn(GetProcAddress, *mut c_void, *mut Initialization) -> u8;
type LevelCallback = unsafe extern "C" fn(*mut c_void, i32);
type LoopCallback = unsafe extern "C" fn();
type ToVariant = unsafe extern "C" fn(*mut VariantData, *mut c_void);
type FromVariant = unsafe extern "C" fn(*mut c_void, *mut VariantData);
type Destructor = unsafe extern "C" fn(*mut c_void);
type UtilityFunction = unsafe extern "C" fn(*mut c_void, *const *const VariantData, i32);

#[repr(C)]
pub struct Initialization {
    minimum_level: i32,
    userdata: *mut c_void,
    initialize: Option<LevelCallback>,
    deinitialize: Option<LevelCallback>,
}

#[repr(C)]
#[derive(Clone, Copy)]
struct LoopCallbacks {
    startup: Option<LoopCallback>,
    shutdown: Option<LoopCallback>,
    frame: Option<LoopCallback>,
}

#[repr(C)]
#[derive(Default)]
struct CallError {
    error: i32,
    argument: i32,
    expected: i32,
}

type MethodCall =
    unsafe extern "C" fn(*mut c_void, *mut c_void, *const *const VariantData, i64, *mut VariantData, *mut CallError);
type MethodPtrCall = unsafe extern "C" fn(*mut c_void, *mut c_void, *const *const c_void, *mut c_void);
type RegisterMethod = unsafe extern "C" fn(*mut c_void, *const Opaque8, *const ClassMethodInfo);

/// `GDExtensionClassMethodInfo`: what a plugin passes when it registers a method.
#[repr(C)]
#[derive(Clone, Copy)]
struct ClassMethodInfo {
    name: *const Opaque8,
    method_userdata: *mut c_void,
    call_func: Option<MethodCall>,
    ptrcall_func: Option<MethodPtrCall>,
    method_flags: u32,
    has_return_value: u8,
    return_value_info: *mut c_void,
    return_value_metadata: i32,
    argument_count: u32,
    arguments_info: *mut c_void,
    arguments_metadata: *mut c_void,
    default_argument_count: u32,
    default_arguments: *mut c_void,
}

/// A Variant's storage: 24 bytes on 64-bit builds.
#[repr(C, align(8))]
struct VariantData([u8; 24]);

/// String and StringName storage: 8 bytes.
#[repr(C, align(8))]
struct Opaque8([u8; 8]);

/// The engine functions the loader uses, looked up once at load time.
#[derive(Clone, Copy)]
struct Api {
    variant_destroy: unsafe extern "C" fn(*mut VariantData),
    variant_call: unsafe extern "C" fn(
        *mut VariantData,
        *const Opaque8,
        *const *const VariantData,
        i64,
        *mut VariantData,
        *mut CallError,
    ),
    variant_get_type: unsafe extern "C" fn(*const VariantData) -> i32,
    string_new: unsafe extern "C" fn(*mut Opaque8, *const c_char),
    string_name_new: unsafe extern "C" fn(*mut Opaque8, *const c_char),
    global_get_singleton: unsafe extern "C" fn(*const Opaque8) -> *mut c_void,
    print_error: unsafe extern "C" fn(*const c_char, *const c_char, *const c_char, i32, u8),
    register_loop: unsafe extern "C" fn(*mut c_void, *const LoopCallbacks),
    from_bool: ToVariant,
    from_string: ToVariant,
    from_object: ToVariant,
    to_bool: FromVariant,
    to_object: FromVariant,
    destroy_string: Destructor,
    destroy_string_name: Destructor,
    print: Option<UtilityFunction>,
}

impl Api {
    /// Looks up every function the loader needs. Fails if the engine lacks one.
    unsafe fn load(gpa: GetProcAddress) -> Result<Api, String> {
        unsafe fn get<T>(gpa: GetProcAddress, name: &CStr) -> Result<T, String> {
            assert_eq!(size_of::<T>(), size_of::<*const c_void>());
            let p = unsafe { gpa(name.as_ptr()) };
            if p.is_null() {
                return Err(format!("the engine has no `{}`", name.to_string_lossy()));
            }
            Ok(unsafe { transmute_copy::<*const c_void, T>(&p) })
        }
        fn need<T>(f: Option<T>, what: &str) -> Result<T, String> {
            f.ok_or_else(|| format!("the engine has no {what}"))
        }

        let to_variant: unsafe extern "C" fn(i32) -> Option<ToVariant> =
            unsafe { get(gpa, c"get_variant_from_type_constructor")? };
        let from_variant: unsafe extern "C" fn(i32) -> Option<FromVariant> =
            unsafe { get(gpa, c"get_variant_to_type_constructor")? };
        let destructor: unsafe extern "C" fn(i32) -> Option<Destructor> =
            unsafe { get(gpa, c"variant_get_ptr_destructor")? };
        let utility: unsafe extern "C" fn(*const Opaque8, i64) -> Option<UtilityFunction> =
            unsafe { get(gpa, c"variant_get_ptr_utility_function")? };

        let mut api = Api {
            variant_destroy: unsafe { get(gpa, c"variant_destroy")? },
            variant_call: unsafe { get(gpa, c"variant_call")? },
            variant_get_type: unsafe { get(gpa, c"variant_get_type")? },
            string_new: unsafe { get(gpa, c"string_new_with_utf8_chars")? },
            string_name_new: unsafe { get(gpa, c"string_name_new_with_utf8_chars")? },
            global_get_singleton: unsafe { get(gpa, c"global_get_singleton")? },
            print_error: unsafe { get(gpa, c"print_error")? },
            register_loop: unsafe { get(gpa, c"register_main_loop_callbacks")? },
            from_bool: need(unsafe { to_variant(TYPE_BOOL) }, "bool to Variant")?,
            from_string: need(unsafe { to_variant(TYPE_STRING) }, "String to Variant")?,
            from_object: need(unsafe { to_variant(TYPE_OBJECT) }, "Object to Variant")?,
            to_bool: need(unsafe { from_variant(TYPE_BOOL) }, "Variant to bool")?,
            to_object: need(unsafe { from_variant(TYPE_OBJECT) }, "Variant to Object")?,
            destroy_string: need(unsafe { destructor(TYPE_STRING) }, "String destructor")?,
            destroy_string_name: need(unsafe { destructor(TYPE_STRING_NAME) }, "StringName destructor")?,
            print: None,
        };
        // `print` is looked up by name plus `PRINT_HASH`; the name needs the StringName
        // functions above. A missing `print` is not fatal: the caller reports it.
        let name = GName::with(&api, "print");
        api.print = unsafe { utility(name.ptr(), PRINT_HASH) };
        drop(name);
        Ok(api)
    }
}

// --- State ---

static API: OnceLock<Api> = OnceLock::new();
static REAL_GPA: OnceLock<GetProcAddress> = OnceLock::new();
static LIBRARY: AtomicUsize = AtomicUsize::new(0);
static ORIGINAL: OnceLock<Original> = OnceLock::new();
/// No main-loop callbacks: what the real Sentry has until it registers some through the shim.
const NO_LOOP: LoopCallbacks = LoopCallbacks { startup: None, shutdown: None, frame: None };
static ORIGINAL_LOOP: Mutex<LoopCallbacks> = Mutex::new(NO_LOOP);
static PENDING_LOG: Mutex<Vec<(bool, String)>> = Mutex::new(Vec::new());
static LOG_READY: AtomicBool = AtomicBool::new(false);
static SENTRY_MUTED: AtomicBool = AtomicBool::new(false);
static SENTRY_WATCH: AtomicBool = AtomicBool::new(false);
static FRAMES: AtomicU64 = AtomicU64::new(0);
/// The engine's own method registration, which the real Sentry reaches through `shim_gpa`.
static REAL_REGISTER_METHOD: OnceLock<RegisterMethod> = OnceLock::new();
/// The interned StringName data of "SentrySDK" and "init". StringNames with the same text
/// share one data pointer, so comparing pointers compares names.
static SENTRY_INIT_NAMES: OnceLock<(usize, usize)> = OnceLock::new();
static IN_EDITOR: AtomicBool = AtomicBool::new(false);

/// The real Sentry plugin's callbacks, as its own init function filled them in.
struct Original {
    userdata: usize,
    initialize: Option<LevelCallback>,
    deinitialize: Option<LevelCallback>,
}

fn api() -> &'static Api {
    API.get().expect("the engine API is loaded before anything calls into it")
}

fn lock<T>(m: &Mutex<T>) -> MutexGuard<'_, T> {
    m.lock().unwrap_or_else(|poisoned| poisoned.into_inner())
}

// --- Engine values ---

/// An owned Variant, destroyed on drop.
struct Var(VariantData);

impl Var {
    fn string(s: &str) -> Var {
        let api = api();
        let text = cstring(s);
        let mut gs = MaybeUninit::<Opaque8>::uninit();
        let mut data = MaybeUninit::<VariantData>::uninit();
        unsafe {
            (api.string_new)(gs.as_mut_ptr(), text.as_ptr());
            (api.from_string)(data.as_mut_ptr(), gs.as_mut_ptr().cast());
            (api.destroy_string)(gs.as_mut_ptr().cast());
            Var(data.assume_init())
        }
    }

    fn bool(b: bool) -> Var {
        let mut value = u8::from(b);
        let mut data = MaybeUninit::<VariantData>::uninit();
        unsafe {
            (api().from_bool)(data.as_mut_ptr(), (&raw mut value).cast());
            Var(data.assume_init())
        }
    }

    fn object(obj: *mut c_void) -> Var {
        let mut ptr = obj;
        let mut data = MaybeUninit::<VariantData>::uninit();
        unsafe {
            (api().from_object)(data.as_mut_ptr(), (&raw mut ptr).cast());
            Var(data.assume_init())
        }
    }

    fn type_id(&self) -> i32 {
        unsafe { (api().variant_get_type)(&self.0) }
    }

    fn as_bool(&self) -> Option<bool> {
        if self.type_id() != TYPE_BOOL {
            return None;
        }
        let mut out = 0u8;
        unsafe { (api().to_bool)((&raw mut out).cast(), (&raw const self.0).cast_mut()) };
        Some(out != 0)
    }

    /// The object pointer, or null if this isn't a live object.
    fn as_object(&self) -> *mut c_void {
        if self.type_id() != TYPE_OBJECT {
            return null_mut();
        }
        let mut out: *mut c_void = null_mut();
        unsafe { (api().to_object)((&raw mut out).cast(), (&raw const self.0).cast_mut()) };
        out
    }

    fn is_object(&self) -> bool {
        !self.as_object().is_null()
    }

    /// Calls a method on this value by name, as GDScript would.
    fn call(&mut self, method: &str, args: &[&Var]) -> Result<Var, String> {
        let api = api();
        let name = GName::with(api, method);
        let ptrs: Vec<*const VariantData> = args.iter().map(|a| &raw const a.0).collect();
        let mut ret = MaybeUninit::<VariantData>::uninit();
        let mut err = CallError::default();
        let ret = unsafe {
            (api.variant_call)(&mut self.0, name.ptr(), ptrs.as_ptr(), ptrs.len() as i64, ret.as_mut_ptr(), &mut err);
            // The engine constructs the return value even when the call fails.
            Var(ret.assume_init())
        };
        if err.error != 0 {
            return Err(format!(
                "calling `{method}` failed (error {}, argument {}, expected {})",
                err.error, err.argument, err.expected
            ));
        }
        Ok(ret)
    }

    fn call_bool(&mut self, method: &str, args: &[&Var]) -> Result<bool, String> {
        self.call(method, args)?
            .as_bool()
            .ok_or_else(|| format!("`{method}` didn't return a bool"))
    }
}

impl Drop for Var {
    fn drop(&mut self) {
        unsafe { (api().variant_destroy)(&mut self.0) }
    }
}

/// An owned StringName, destroyed on drop.
struct GName(Opaque8, Destructor);

impl GName {
    fn with(api: &Api, s: &str) -> GName {
        let text = cstring(s);
        let mut sn = MaybeUninit::<Opaque8>::uninit();
        unsafe {
            (api.string_name_new)(sn.as_mut_ptr(), text.as_ptr());
            GName(sn.assume_init(), api.destroy_string_name)
        }
    }

    fn ptr(&self) -> *const Opaque8 {
        &self.0
    }
}

impl Drop for GName {
    fn drop(&mut self) {
        unsafe { (self.1)((&raw mut self.0).cast()) }
    }
}

fn cstring(s: &str) -> CString {
    CString::new(s.replace('\0', " ")).unwrap_or_default()
}

/// An engine singleton such as `ProjectSettings`, as a Variant.
fn singleton(name: &str) -> Result<Var, String> {
    let n = GName::with(api(), name);
    let obj = unsafe { (api().global_get_singleton)(n.ptr()) };
    if obj.is_null() {
        return Err(format!("the engine has no `{name}` singleton"));
    }
    Ok(Var::object(obj))
}

// --- Logging ---
//
// The game's log file opens after our first callbacks run, so lines wait in a buffer
// until the SERVERS level, when the file is open.

fn log(line: impl Into<String>) {
    emit(false, line.into());
}

fn log_error(line: impl Into<String>) {
    emit(true, line.into());
}

fn emit(is_error: bool, line: String) {
    let line = format!("[modloader] {line}");
    if LOG_READY.load(Ordering::Acquire) {
        write_line(is_error, &line);
    } else {
        lock(&PENDING_LOG).push((is_error, line));
    }
}

fn flush_log() {
    LOG_READY.store(true, Ordering::Release);
    let lines = std::mem::take(&mut *lock(&PENDING_LOG));
    for (is_error, line) in lines {
        write_line(is_error, &line);
    }
}

fn write_line(is_error: bool, line: &str) {
    let Some(api) = API.get() else { return };
    if is_error {
        let text = cstring(line);
        unsafe { (api.print_error)(text.as_ptr(), c"defilade_loader".as_ptr(), c"lib.rs".as_ptr(), 0, 0) };
    } else if let Some(print) = api.print {
        let v = Var::string(line);
        let args = [&raw const v.0];
        unsafe { print(null_mut(), args.as_ptr(), 1) };
    }
}

/// Runs a callback body, stopping any panic at the C boundary.
fn guard(what: &str, f: impl FnOnce()) {
    if catch_unwind(AssertUnwindSafe(f)).is_err() {
        log_error(format!("{what}: internal error, step skipped"));
    }
}

fn yes_no(b: Option<bool>) -> &'static str {
    match b {
        Some(true) => "yes",
        Some(false) => "no",
        None => "unknown",
    }
}

// --- Entry point ---

/// The engine's entry into the Sentry plugin slot.
///
/// # Safety
/// Called once by the engine's GDExtension loader, with valid arguments.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn sentry_gdextension_init(
    gpa: GetProcAddress,
    library: *mut c_void,
    r_init: *mut Initialization,
) -> u8 {
    catch_unwind(AssertUnwindSafe(|| unsafe { entry(gpa, library, r_init) })).unwrap_or(0)
}

unsafe fn entry(gpa: GetProcAddress, library: *mut c_void, r_init: *mut Initialization) -> u8 {
    let _ = REAL_GPA.set(gpa);
    LIBRARY.store(library as usize, Ordering::Release);
    let original = unsafe { load_original() };

    match unsafe { Api::load(gpa) } {
        Ok(found) => {
            if found.print.is_none() {
                // Error lines go through `print_error`, which needs no hash, so this one shows.
                log_error("the engine's `print` was not found by its hash, so normal [modloader] lines can't be shown: only error lines like this one appear");
            }
            let _ = API.set(found);
        }
        Err(_) => {
            // This engine lacks something we need: step aside and let the real Sentry take the slot.
            return match original {
                Ok(init) => unsafe { init(gpa, library, r_init) },
                Err(_) => 0,
            };
        }
    }

    log(format!("defilade_loader v{VERSION} is in the Sentry plugin's slot"));
    let api = api();
    let (sdk, init) = (GName::with(api, "SentrySDK"), GName::with(api, "init"));
    let _ = SENTRY_INIT_NAMES.set(unsafe { (*sdk.ptr().cast::<usize>(), *init.ptr().cast::<usize>()) });
    // Kept alive for the whole run, so their interned data stays put.
    std::mem::forget(sdk);
    std::mem::forget(init);

    // In an editor, settings changed in memory can be saved back to the project, so the
    // loader only chains Sentry there and changes nothing.
    let in_editor = singleton("Engine").and_then(|mut e| e.call_bool("is_editor_hint", &[])).unwrap_or(false);
    IN_EDITOR.store(in_editor, Ordering::Release);
    if in_editor {
        log("running in an editor: hands off, Sentry is only chained");
    }

    match original {
        Ok(init) => {
            let mut theirs = Initialization { minimum_level: LEVEL_SCENE, userdata: null_mut(), initialize: None, deinitialize: None };
            if unsafe { init(shim_gpa, library, &mut theirs) } != 0 {
                let _ = ORIGINAL.set(Original {
                    userdata: theirs.userdata as usize,
                    initialize: theirs.initialize,
                    deinitialize: theirs.deinitialize,
                });
                log("the real Sentry plugin is chained and starts through the loader");
            } else {
                // Its init may have registered loop callbacks through the shim before failing:
                // drop them, so a plugin that didn't start is never called.
                *lock(&ORIGINAL_LOOP) = NO_LOOP;
                log_error("the real Sentry plugin's init failed: carrying on without it");
            }
        }
        Err(e) => log_error(format!("{e}: carrying on without Sentry")),
    }

    unsafe {
        *r_init = Initialization {
            minimum_level: LEVEL_CORE,
            userdata: null_mut(),
            initialize: Some(on_initialize),
            deinitialize: Some(on_deinitialize),
        };
    }
    1
}

/// Loads the real Sentry DLL from this DLL's folder and finds its entry point.
unsafe fn load_original() -> Result<InitFunction, String> {
    let path = own_dir()?.join(ORIGINAL_DLL);
    if !path.is_file() {
        return Err(format!("{ORIGINAL_DLL} is not next to the loader"));
    }
    let wide: Vec<u16> = path.as_os_str().encode_wide().chain(std::iter::once(0)).collect();
    let module = unsafe {
        LoadLibraryExW(wide.as_ptr(), null_mut(), LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_DEFAULT_DIRS)
    };
    if module.is_null() {
        return Err(format!("Windows could not load {ORIGINAL_DLL} (error {})", unsafe { GetLastError() }));
    }
    // Never freed: it lives as long as the game.
    let entry = unsafe { GetProcAddress(module, ORIGINAL_ENTRY.as_ptr()) };
    if entry.is_null() {
        return Err(format!("{ORIGINAL_DLL} has no {}", ORIGINAL_ENTRY.to_string_lossy()));
    }
    Ok(unsafe { transmute::<*const c_void, InitFunction>(entry) })
}

/// The folder this DLL was loaded from.
fn own_dir() -> Result<PathBuf, String> {
    let mut module: *mut c_void = null_mut();
    let address = sentry_gdextension_init as *const c_void;
    let found = unsafe {
        GetModuleHandleExW(
            GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
            address.cast(),
            &mut module,
        )
    };
    if found == 0 {
        return Err(format!("could not find the loader's own DLL (error {})", unsafe { GetLastError() }));
    }
    let mut buf = vec![0u16; 32768];
    let len = unsafe { GetModuleFileNameW(module, buf.as_mut_ptr(), buf.len() as u32) } as usize;
    if len == 0 || len >= buf.len() {
        return Err(format!("could not read the loader's own path (error {})", unsafe { GetLastError() }));
    }
    let path = PathBuf::from(OsString::from_wide(&buf[..len]));
    path.parent().map(PathBuf::from).ok_or_else(|| "the loader's path has no folder".to_string())
}

/// What the real Sentry plugin sees as the engine's function lookup. Two lookups are caught:
/// - `register_main_loop_callbacks`: the engine keeps one set per library, and ours would
///   overwrite theirs, so we call theirs from ours instead.
/// - `classdb_register_extension_class_method`: to swap `SentrySDK.init` for a refusal.
unsafe extern "C" fn shim_gpa(name: *const c_char) -> *const c_void {
    let Some(gpa) = REAL_GPA.get() else { return null() };
    if name.is_null() {
        return unsafe { gpa(name) };
    }
    let wanted = unsafe { CStr::from_ptr(name) };
    if wanted == c"register_main_loop_callbacks" {
        let f: unsafe extern "C" fn(*mut c_void, *const LoopCallbacks) = shim_register_loop;
        return f as *const c_void;
    }
    if wanted == c"classdb_register_extension_class_method" {
        let real = unsafe { gpa(name) };
        if real.is_null() {
            return real;
        }
        let _ = REAL_REGISTER_METHOD.set(unsafe { transmute::<*const c_void, RegisterMethod>(real) });
        let f: RegisterMethod = shim_register_method;
        return f as *const c_void;
    }
    unsafe { gpa(name) }
}

/// Passes each method the real Sentry registers on to the engine, except `SentrySDK.init`,
/// whose call functions are swapped for `refused_call` and `refused_ptrcall`.
unsafe extern "C" fn shim_register_method(library: *mut c_void, class_name: *const Opaque8, info: *const ClassMethodInfo) {
    let Some(&real) = REAL_REGISTER_METHOD.get() else { return };
    let is_init = catch_unwind(AssertUnwindSafe(|| unsafe { is_sentry_init(class_name, info) })).unwrap_or(false);
    if !is_init || IN_EDITOR.load(Ordering::Acquire) {
        unsafe { real(library, class_name, info) };
        return;
    }
    let mut patched = unsafe { *info };
    patched.call_func = Some(refused_call);
    patched.ptrcall_func = Some(refused_ptrcall);
    unsafe { real(library, class_name, &patched) };
    guard("register", || log("Sentry's start method is swapped for a refusal: the game can't start it while modded"));
}

unsafe fn is_sentry_init(class_name: *const Opaque8, info: *const ClassMethodInfo) -> bool {
    let Some(&(sdk, init)) = SENTRY_INIT_NAMES.get() else { return false };
    if class_name.is_null() || info.is_null() || unsafe { (*info).name.is_null() } {
        return false;
    }
    unsafe { *class_name.cast::<usize>() == sdk && *(*info).name.cast::<usize>() == init }
}

/// Stands in for `SentrySDK.init` called from a script: Sentry stays off.
unsafe extern "C" fn refused_call(
    _userdata: *mut c_void,
    _instance: *mut c_void,
    _args: *const *const VariantData,
    _count: i64,
    _ret: *mut VariantData,
    error: *mut CallError,
) {
    if !error.is_null() {
        unsafe { (*error).error = 0 };
    }
    guard("refuse", log_refusal);
}

/// Stands in for `SentrySDK.init` called through a typed call: Sentry stays off.
unsafe extern "C" fn refused_ptrcall(_userdata: *mut c_void, _instance: *mut c_void, _args: *const *const c_void, _ret: *mut c_void) {
    guard("refuse", log_refusal);
}

fn log_refusal() {
    log("the game asked Sentry to start: refused, so no crash reports go out while modded");
}

unsafe extern "C" fn shim_register_loop(_library: *mut c_void, callbacks: *const LoopCallbacks) {
    if !callbacks.is_null() {
        *lock(&ORIGINAL_LOOP) = unsafe { *callbacks };
    }
}

fn original_loop() -> LoopCallbacks {
    *lock(&ORIGINAL_LOOP)
}

// --- Engine callbacks ---

unsafe extern "C" fn on_initialize(_userdata: *mut c_void, level: i32) {
    guard("initialize", || {
        if level == LEVEL_SERVERS {
            flush_log();
        }
        // Sentry starts at SCENE, so this must land before the SCENE call below.
        if level <= LEVEL_SCENE && !SENTRY_MUTED.load(Ordering::Acquire) && !IN_EDITOR.load(Ordering::Acquire) {
            match mute_sentry() {
                Ok(()) => SENTRY_MUTED.store(true, Ordering::Release),
                Err(e) if level == LEVEL_SCENE => {
                    log_error(format!("could not switch crash reports off before Sentry starts: {e}"))
                }
                Err(_) => {} // Retried at the next level.
            }
        }
    });

    if let Some(theirs) = ORIGINAL.get()
        && let Some(f) = theirs.initialize
    {
        unsafe { f(theirs.userdata as *mut c_void, level) };
    }

    // Sentry starts inside its own SCENE init, just above. If it started anyway (say, switching
    // reports off failed), close it now, before the first frame. This is the main thread, which
    // `SentrySDK.close` needs. The startup and frame checks still follow.
    if level == LEVEL_SCENE && !IN_EDITOR.load(Ordering::Acquire) {
        guard("initialize", || {
            match sentry_loaded().and_then(|loaded| if loaded { close_sentry_if_running() } else { Ok(false) }) {
                Ok(true) => log("Sentry started during engine start: closed it, so no crash report goes out"),
                Ok(false) => {}
                Err(e) => log_error(format!("could not check Sentry right after its start-up: {e}")),
            }
        });
    }

    if level == LEVEL_CORE {
        guard("initialize", || {
            let ours = LoopCallbacks { startup: Some(on_startup), shutdown: Some(on_shutdown), frame: Some(on_frame) };
            let library = LIBRARY.load(Ordering::Acquire) as *mut c_void;
            unsafe { (api().register_loop)(library, &ours) };
        });
    }
}

unsafe extern "C" fn on_deinitialize(_userdata: *mut c_void, level: i32) {
    if let Some(theirs) = ORIGINAL.get()
        && let Some(f) = theirs.deinitialize
    {
        unsafe { f(theirs.userdata as *mut c_void, level) };
    }
}

unsafe extern "C" fn on_startup() {
    if let Some(f) = original_loop().startup {
        unsafe { f() };
    }
    guard("startup", || {
        flush_log();
        if let Err(e) = startup() {
            log_error(e);
        }
    });
}

unsafe extern "C" fn on_shutdown() {
    if let Some(f) = original_loop().shutdown {
        unsafe { f() };
    }
}

unsafe extern "C" fn on_frame() {
    if let Some(f) = original_loop().frame {
        unsafe { f() };
    }
    let n = FRAMES.fetch_add(1, Ordering::Relaxed) + 1;
    if n.is_multiple_of(SENTRY_CHECK_EVERY_FRAMES) && SENTRY_WATCH.load(Ordering::Acquire) {
        guard("frame", || match close_sentry_if_running() {
            Ok(true) => log("Sentry was started during play: closed it, so no crash report goes out"),
            Ok(false) => {}
            Err(e) => {
                SENTRY_WATCH.store(false, Ordering::Release);
                log_error(format!("stopped watching Sentry: {e}"));
            }
        });
    }
}

// --- What the loader does ---

/// Blanks Sentry's report address and auto start before Sentry reads them.
fn mute_sentry() -> Result<(), String> {
    let mut settings = singleton("ProjectSettings")?;
    let dsn_key = Var::string("sentry/options/dsn");
    let had_dsn = settings
        .call("get_setting", &[&dsn_key, &Var::string("")])
        .and_then(|mut v| v.call_bool("is_empty", &[]))
        .ok()
        .map(|empty| !empty);
    settings.call("set_setting", &[&dsn_key, &Var::string("")])?;
    settings.call("set_setting", &[&Var::string("sentry/options/auto_init"), &Var::bool(false)])?;

    // Sentry falls back to this variable when the setting is blank.
    let mut os = singleton("OS")?;
    let env_key = Var::string("SENTRY_DSN");
    let had_env = os.call_bool("has_environment", &[&env_key])?;
    if had_env {
        os.call("unset_environment", &[&env_key])?;
    }
    log(format!(
        "crash reports off while modded: the game had a report address in its settings: {}, in the environment: {}; blanked, and auto start off",
        yes_no(had_dsn),
        yes_no(Some(had_env))
    ));
    Ok(())
}

/// Whether the real Sentry is loaded, that is, its `SentrySDK` singleton is registered.
fn sentry_loaded() -> Result<bool, String> {
    singleton("Engine")?.call_bool("has_singleton", &[&Var::string("SentrySDK")])
}

/// Closes Sentry if it is running. Returns whether it was.
fn close_sentry_if_running() -> Result<bool, String> {
    let mut sdk = singleton("SentrySDK")?;
    if sdk.call_bool("is_enabled", &[])? {
        sdk.call("close", &[])?;
        return Ok(true);
    }
    Ok(false)
}

/// Runs once the scene tree exists: checks Sentry, then adds our scripts.
fn startup() -> Result<(), String> {
    if IN_EDITOR.load(Ordering::Acquire) {
        return Ok(());
    }
    if sentry_loaded()? {
        if close_sentry_if_running()? {
            log("Sentry had started anyway: closed it, so no crash report goes out");
        } else {
            log("Sentry is loaded but not running: no crash reports go out");
        }
        SENTRY_WATCH.store(true, Ordering::Release);
    } else {
        log("Sentry is not loaded in this game: nothing to switch off");
    }
    for (path, node_name) in SCRIPTS {
        // One broken script must not keep the others out.
        if let Err(e) = add_script(path, node_name) {
            log_error(e);
        }
    }
    Ok(())
}

/// Loads one script and adds it under the root as `node_name`, just before the main scene.
fn add_script(path: &str, node_name: &str) -> Result<(), String> {
    let mut loader = singleton("ResourceLoader")?;
    let path_var = Var::string(path);
    if !loader.call_bool("exists", &[&path_var])? {
        log(format!("no {path}: nothing to load"));
        return Ok(());
    }
    let mut script = loader.call("load", &[&path_var])?;
    if !script.is_object() {
        return Err(format!("{path} did not load: the engine's error above says why"));
    }
    if !script.call_bool("can_instantiate", &[])? {
        return Err(format!("{path} has errors, so it can't run: the engine's error above says which"));
    }
    let mut node = script.call("new", &[])?;
    if !node.is_object() || !node.call_bool("is_class", &[&Var::string("Node")])? {
        return Err(format!("{path} must extend Node"));
    }
    node.call("set_name", &[&Var::string(node_name)])?;

    let mut tree = singleton("Engine")?.call("get_main_loop", &[])?;
    if !tree.is_object() {
        return Err("the game has no main loop yet".to_string());
    }
    let mut root = tree.call("get_root", &[])?;
    root.call("add_child", &[&node])?;
    let mut scene = tree.call("get_current_scene", &[])?;
    let place = if scene.is_object() {
        let index = scene.call("get_index", &[])?;
        root.call("move_child", &[&node, &index])?;
        "before the main scene, like an autoload"
    } else {
        "last under the root"
    };
    log(format!("{path} added as /root/{node_name}, {place}"));
    Ok(())
}

// --- kernel32 ---

const GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT: u32 = 0x2;
const GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS: u32 = 0x4;
const LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR: u32 = 0x100;
const LOAD_LIBRARY_SEARCH_DEFAULT_DIRS: u32 = 0x1000;

#[link(name = "kernel32")]
unsafe extern "system" {
    fn GetModuleHandleExW(flags: u32, module_name: *const u16, module: *mut *mut c_void) -> i32;
    fn GetModuleFileNameW(module: *mut c_void, filename: *mut u16, size: u32) -> u32;
    fn LoadLibraryExW(file_name: *const u16, file: *mut c_void, flags: u32) -> *mut c_void;
    fn GetProcAddress(module: *mut c_void, proc_name: *const c_char) -> *const c_void;
    fn GetLastError() -> u32;
}
