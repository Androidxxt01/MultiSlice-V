#[cfg(feature = "astc")]
mod astc;
mod atlas;
mod detail;
mod image;
#[cfg(feature = "audio")]
mod ogg;
mod pack;
mod quant;
mod resize;

use image::EncodeSettings;
use rayon::prelude::*;
use serde::Serialize;
use std::collections::{BTreeMap, HashMap};
use std::sync::{Arc, Mutex, OnceLock};
use xxhash_rust::xxh3::{xxh3_128, xxh3_64};
use std::fs;
use std::io::{self, Read, Write};
use std::path::{Path, PathBuf};
use std::process::ExitCode;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::time::{Duration, Instant};

const USAGE: &str = "ms-optimizer <command>

commands:
  pack                 read a pack request as JSON from stdin and print the best layout
  astc                 read a list of textures as JSON from stdin, compress them to ASTC and print
                       the block size, PSNR and size of each one
  astc-decode IN OUT   turn an ASTC texture back into a PNG
  ogg PATHS...         losslessly shrink every Vorbis file in PATHS in place
                       --dry-run --report FILE --jobs N
  encode               read raw pixels from stdin and print an optimized PNG
                       --width N --height N --channels 1-4
  png PATHS...         losslessly shrink every PNG in PATHS in place
                       --dry-run --report FILE --jobs N --timeout SECONDS
  scan PATHS...        print a JSON report of sizes, duplicate files and heavy textures
                       --texture-limit PIXELS
  quantize             read raw RGBA from stdin and print the smallest palette version that keeps
                       --min-psnr, or nothing when none does
                       --width N --height N --colors N --min-colors N --min-psnr F
  atlas PNG            trim, repack and encode one image and its Sparrow XML, print JSON
                       --xml PATH --trim --repack --atlas-limit N --max-size N
                       --area-ratio F --size-growth F --dry-run
                       --quantize --colors N --min-colors N --min-psnr F
                       --merge-tolerance N  merge frames that differ by at most N per channel
                       --prefer-area        pick the smallest texture instead of the smallest file
                       --max-size N         downscale bigger atlases with Lanczos, reported as original_size

every command takes --threads N to limit the worker threads (RAYON_NUM_THREADS works too)

encoder options for encode and png:
  --level 0-6 --compression 1-12 --zopfli-limit BYTES --zopfli-iterations N";

struct Args {
    values: BTreeMap<String, String>,
    flags: Vec<String>,
    paths: Vec<String>,
}

fn parse_args(raw: &[String]) -> Args {
    let mut values = BTreeMap::new();
    let mut flags = Vec::new();
    let mut paths = Vec::new();
    let mut index = 0;
    while index < raw.len() {
        let arg = &raw[index];
        if let Some(name) = arg.strip_prefix("--") {
            if let Some((key, value)) = name.split_once('=') {
                values.insert(key.to_string(), value.to_string());
            } else if index + 1 < raw.len() && !raw[index + 1].starts_with("--") && takes_value(name) {
                values.insert(name.to_string(), raw[index + 1].clone());
                index += 1;
            } else {
                flags.push(name.to_string());
            }
        } else {
            paths.push(arg.clone());
        }
        index += 1;
    }
    Args { values, flags, paths }
}

fn takes_value(name: &str) -> bool {
    matches!(
        name,
        "width" | "height" | "channels" | "level" | "compression" | "zopfli-limit" | "zopfli-iterations" | "report" | "jobs" | "timeout" | "texture-limit" | "xml" | "atlas-limit" | "max-size" | "area-ratio" | "size-growth" | "colors" | "min-colors" | "min-psnr" | "merge-tolerance" | "threads"
    )
}

impl Args {
    fn number<T: std::str::FromStr>(&self, name: &str, fallback: T) -> T {
        self.values.get(name).and_then(|v| v.parse().ok()).unwrap_or(fallback)
    }

    fn flag(&self, name: &str) -> bool {
        self.flags.iter().any(|f| f == name)
    }

    fn settings(&self) -> EncodeSettings {
        let timeout: f64 = self.number("timeout", 0.0);
        EncodeSettings {
            level: self.number("level", 4),
            compression: self.number("compression", 12),
            zopfli_limit: self.number("zopfli-limit", 0),
            zopfli_iterations: self.number("zopfli-iterations", 15),
            timeout: if timeout > 0.0 { Some(Duration::from_secs_f64(timeout)) } else { None },
        }
    }
}

fn collect(paths: &[String], extensions: &[&str]) -> Vec<PathBuf> {
    let mut result = Vec::new();
    let mut stack: Vec<PathBuf> = paths.iter().map(PathBuf::from).collect();
    while let Some(path) = stack.pop() {
        if path.is_dir() {
            if path.file_name().map_or(false, |n| n == ".git") {
                continue;
            }
            if let Ok(entries) = fs::read_dir(&path) {
                for entry in entries.flatten() {
                    stack.push(entry.path());
                }
            }
        } else if extensions.is_empty() || matches_extension(&path, extensions) {
            result.push(path);
        }
    }
    result.sort();
    result
}

fn matches_extension(path: &Path, extensions: &[&str]) -> bool {
    path.extension().and_then(|e| e.to_str()).map_or(false, |e| extensions.iter().any(|x| e.eq_ignore_ascii_case(x)))
}

fn run_pack() -> Result<(), String> {
    let mut input = String::new();
    io::stdin().read_to_string(&mut input).map_err(|e| e.to_string())?;
    let request: pack::PackRequest = serde_json::from_str(&input).map_err(|e| e.to_string())?;
    let result = pack::pack(&request);
    let output = serde_json::to_string(&result).map_err(|e| e.to_string())?;
    println!("{output}");
    Ok(())
}

fn run_encode(args: &Args) -> Result<(), String> {
    let width: u32 = args.number("width", 0);
    let height: u32 = args.number("height", 0);
    let channels: u8 = args.number("channels", 4);
    if width == 0 || height == 0 {
        return Err("--width and --height are required".into());
    }
    let mut data = Vec::new();
    io::stdin().read_to_end(&mut data).map_err(|e| e.to_string())?;
    let png = image::encode_raw(width, height, channels, data, &args.settings())?;
    io::stdout().write_all(&png).map_err(|e| e.to_string())?;
    Ok(())
}

fn run_quantize(args: &Args) -> Result<(), String> {
    let width: usize = args.number("width", 0);
    let height: usize = args.number("height", 0);
    if width == 0 || height == 0 {
        return Err("--width and --height are required".into());
    }
    let mut data = Vec::new();
    io::stdin().read_to_end(&mut data).map_err(|e| e.to_string())?;
    if data.len() != width * height * 4 {
        return Err(format!("expected {} bytes of RGBA pixels, got {}", width * height * 4, data.len()));
    }
    let min_psnr: f64 = args.number("min-psnr", 42.0);
    let steps = quant::ladder(args.number("colors", 256), args.number("min-colors", 16));
    let (candidates, _) = quant::quantize_ladder(&data, width, height, &steps, min_psnr);
    if candidates.is_empty() {
        return Ok(());
    }
    let quick = EncodeSettings { level: 1, compression: 8, zopfli_limit: 0, zopfli_iterations: 1, timeout: None };
    let sizes: Vec<usize> = candidates
        .par_iter()
        .map(|c| image::encode_raw(width as u32, height as u32, 4, c.data.clone(), &quick).map(|d| d.len()).unwrap_or(usize::MAX))
        .collect();
    let chosen = (0..sizes.len()).min_by_key(|&i| sizes[i]).unwrap_or(0);
    let picked = &candidates[chosen];
    eprintln!("{} {:.2}", picked.colors, picked.score);
    io::stdout().write_all(&picked.data).map_err(|e| e.to_string())?;
    Ok(())
}

#[cfg(feature = "astc")]
fn run_astc() -> Result<(), String> {
    let mut input = String::new();
    io::stdin().read_to_string(&mut input).map_err(|e| e.to_string())?;
    let request: astc::Request = serde_json::from_str(&input).map_err(|e| e.to_string())?;
    let results = astc::run(&request);
    println!("{}", serde_json::to_string(&results).map_err(|e| e.to_string())?);
    Ok(())
}

#[cfg(not(feature = "astc"))]
fn run_astc() -> Result<(), String> {
    Err("this build has no ASTC encoder".into())
}

#[cfg(feature = "astc")]
fn run_astc_decode(args: &Args) -> Result<(), String> {
    let [from, to] = args.paths.as_slice() else {
        return Err("astc-decode needs an ASTC file and a PNG path".into());
    };
    let data = fs::read(from).map_err(|e| e.to_string())?;
    let (width, height, pixels) = astc::decode(&data)?;
    let png = image::encode_raw(width, height, 4, pixels, &args.settings())?;
    fs::write(to, png).map_err(|e| e.to_string())
}

#[cfg(not(feature = "astc"))]
fn run_astc_decode(_: &Args) -> Result<(), String> {
    Err("this build has no ASTC encoder".into())
}

#[derive(Serialize)]
struct FileEntry {
    path: String,
    before: u64,
    after: u64,
    error: Option<String>,
}

#[derive(Serialize)]
struct FileReport {
    files: usize,
    changed: usize,
    before: u64,
    after: u64,
    seconds: f64,
    entries: Vec<FileEntry>,
}

fn run_png(args: &Args) -> Result<(), String> {
    let settings = args.settings();
    shrink_files(args, "png", |data| image::optimize_png(data, &settings))
}

#[cfg(feature = "audio")]
fn run_ogg(args: &Args) -> Result<(), String> {
    shrink_files(args, "ogg", ogg::optimize)
}

#[cfg(not(feature = "audio"))]
fn run_ogg(_: &Args) -> Result<(), String> {
    Err("this build has no Vorbis support".into())
}

fn shrink_files(args: &Args, extension: &str, shrink: impl Fn(&[u8]) -> Result<Option<Vec<u8>>, String> + Sync) -> Result<(), String> {
    let jobs: usize = args.number("jobs", 0);
    if jobs > 0 {
        let _ = rayon::ThreadPoolBuilder::new().num_threads(jobs).build_global();
    }
    let dry_run = args.flag("dry-run");
    let mut files: Vec<(PathBuf, u64)> = collect(&args.paths, &[extension]).into_iter().map(|p| {
        let size = fs::metadata(&p).map(|m| m.len()).unwrap_or(0);
        (p, size)
    }).collect();
    files.sort_by(|a, b| b.1.cmp(&a.1));
    let started = Instant::now();
    let done = AtomicUsize::new(0);
    let total = files.len();
    let shared: Mutex<HashMap<u128, Arc<OnceLock<Result<Option<Vec<u8>>, String>>>>> = Mutex::new(HashMap::new());
    let mut entries: Vec<FileEntry> = files
        .par_iter()
        .map(|(path, _)| {
            let display = path.to_string_lossy().replace('\\', "/");
            let original = match fs::read(path) {
                Ok(data) => data,
                Err(e) => return FileEntry { path: display, before: 0, after: 0, error: Some(e.to_string()) },
            };
            let before = original.len() as u64;
            let key = xxh3_128(&original);
            let slot = shared.lock().unwrap().entry(key).or_default().clone();
            let result = slot.get_or_init(|| shrink(&original)).clone();
            let finished = done.fetch_add(1, Ordering::Relaxed) + 1;
            let entry = match result {
                Ok(Some(optimized)) => {
                    let after = optimized.len() as u64;
                    let error = if dry_run { None } else { write_atomic(path, &optimized).err() };
                    FileEntry { path: display, before, after: if error.is_some() { before } else { after }, error }
                }
                Ok(None) => FileEntry { path: display, before, after: before, error: None },
                Err(e) => FileEntry { path: display, before, after: before, error: Some(e) },
            };
            eprintln!("[{finished}/{total}] {} {} -> {}", entry.path, entry.before, entry.after);
            entry
        })
        .collect();
    entries.sort_by(|a, b| a.path.cmp(&b.path));
    let before: u64 = entries.iter().map(|e| e.before).sum();
    let after: u64 = entries.iter().map(|e| e.after).sum();
    let report = FileReport {
        files: entries.len(),
        changed: entries.iter().filter(|e| e.after < e.before).count(),
        before,
        after,
        seconds: started.elapsed().as_secs_f64(),
        entries,
    };
    eprintln!(
        "{} of {} {} files shrunk, {} -> {} ({:.1}% saved) in {:.1}s",
        report.changed,
        report.files,
        extension.to_uppercase(),
        human(report.before),
        human(report.after),
        if report.before > 0 { 100.0 * (report.before - report.after) as f64 / report.before as f64 } else { 0.0 },
        report.seconds
    );
    if let Some(path) = args.values.get("report") {
        fs::write(path, serde_json::to_string_pretty(&report).map_err(|e| e.to_string())?).map_err(|e| e.to_string())?;
    }
    Ok(())
}

fn write_atomic(path: &Path, data: &[u8]) -> Result<(), String> {
    let temp = path.with_extension("optimizer.tmp");
    fs::write(&temp, data).map_err(|e| e.to_string())?;
    fs::rename(&temp, path).map_err(|e| {
        let _ = fs::remove_file(&temp);
        e.to_string()
    })
}

#[derive(Serialize)]
struct ScanKind {
    files: usize,
    bytes: u64,
}

#[derive(Serialize)]
struct Duplicate {
    bytes: u64,
    paths: Vec<String>,
}

#[derive(Serialize)]
struct HeavyTexture {
    path: String,
    width: u32,
    height: u32,
    bytes: u64,
}

#[derive(Serialize)]
struct ScanReport {
    files: usize,
    bytes: u64,
    kinds: BTreeMap<String, ScanKind>,
    duplicates: Vec<Duplicate>,
    duplicate_bytes: u64,
    heavy_textures: Vec<HeavyTexture>,
}

fn png_size(data: &[u8]) -> Option<(u32, u32)> {
    if data.len() < 24 || &data[..8] != b"\x89PNG\r\n\x1a\n" {
        return None;
    }
    Some((u32::from_be_bytes(data[16..20].try_into().ok()?), u32::from_be_bytes(data[20..24].try_into().ok()?)))
}

fn png_header(path: &Path) -> Option<(u32, u32)> {
    let mut header = [0u8; 24];
    let mut file = fs::File::open(path).ok()?;
    file.read_exact(&mut header).ok()?;
    png_size(&header)
}

fn run_scan(args: &Args) -> Result<(), String> {
    let limit: u64 = args.number("texture-limit", 4096u64 * 4096);
    let files = collect(&args.paths, &[]);
    let sized: Vec<(PathBuf, u64)> = files.par_iter().filter_map(|p| fs::metadata(p).ok().map(|m| (p.clone(), m.len()))).collect();
    let mut by_size: HashMap<u64, usize> = HashMap::new();
    for (_, size) in &sized {
        *by_size.entry(*size).or_insert(0) += 1;
    }
    let hashed: Vec<(PathBuf, u64, String, Option<(u32, u32)>)> = sized
        .par_iter()
        .map(|(path, size)| {
            let digest = if *size > 0 && by_size[size] > 1 {
                fs::read(path).map(|data| format!("{:016x}", xxh3_64(&data))).unwrap_or_default()
            } else {
                String::new()
            };
            let dimensions = if matches_extension(path, &["png"]) { png_header(path) } else { None };
            (path.clone(), *size, digest, dimensions)
        })
        .collect();
    let mut kinds: BTreeMap<String, ScanKind> = BTreeMap::new();
    let mut groups: BTreeMap<String, Vec<(String, u64)>> = BTreeMap::new();
    let mut heavy = Vec::new();
    let mut bytes = 0;
    for (path, size, digest, dimensions) in hashed.iter() {
        let display = path.to_string_lossy().replace('\\', "/");
        let extension = path.extension().and_then(|e| e.to_str()).unwrap_or("").to_lowercase();
        let kind = kinds.entry(extension).or_insert(ScanKind { files: 0, bytes: 0 });
        kind.files += 1;
        kind.bytes += size;
        bytes += size;
        if *size > 0 && !digest.is_empty() {
            groups.entry(format!("{size}:{digest}")).or_default().push((display.clone(), *size));
        }
        if let Some((w, h)) = dimensions {
            if (*w as u64) * (*h as u64) > limit || *w > 8192 || *h > 8192 {
                heavy.push(HeavyTexture { path: display, width: *w, height: *h, bytes: *size });
            }
        }
    }
    let mut duplicates: Vec<Duplicate> = groups
        .into_values()
        .filter(|g| g.len() > 1)
        .map(|g| Duplicate { bytes: g[0].1, paths: g.into_iter().map(|(p, _)| p).collect() })
        .collect();
    duplicates.sort_by(|a, b| (b.bytes * (b.paths.len() as u64 - 1)).cmp(&(a.bytes * (a.paths.len() as u64 - 1))));
    let duplicate_bytes = duplicates.iter().map(|d| d.bytes * (d.paths.len() as u64 - 1)).sum();
    heavy.sort_by(|a, b| (b.width as u64 * b.height as u64).cmp(&(a.width as u64 * a.height as u64)));
    let report = ScanReport { files: hashed.len(), bytes, kinds, duplicates, duplicate_bytes, heavy_textures: heavy };
    println!("{}", serde_json::to_string_pretty(&report).map_err(|e| e.to_string())?);
    Ok(())
}

fn run_atlas(args: &Args) -> Result<(), String> {
    let Some(path) = args.paths.first() else {
        return Err("atlas needs a PNG path".into());
    };
    let options = atlas::AtlasOptions {
        xml: args.values.get("xml").cloned(),
        trim: args.flag("trim"),
        repack: args.flag("repack"),
        atlas_limit: args.number("atlas-limit", 8192),
        max_size: args.number("max-size", 0),
        area_ratio: args.number("area-ratio", 0.85),
        size_growth: args.number("size-growth", 1.1),
        dry_run: args.flag("dry-run"),
        quantize: args.flag("quantize"),
        colors: args.number("colors", 256),
        min_colors: args.number("min-colors", 16),
        min_psnr: args.number("min-psnr", 42.0),
        merge_tolerance: args.number("merge-tolerance", 0),
        prefer_area: args.flag("prefer-area"),
        settings: args.settings(),
    };
    let result = atlas::optimize(Path::new(path), &options)?;
    println!("{}", serde_json::to_string(&result).map_err(|e| e.to_string())?);
    Ok(())
}

fn human(bytes: u64) -> String {
    let units = ["B", "KB", "MB", "GB"];
    let mut value = bytes as f64;
    let mut unit = 0;
    while value >= 1024.0 && unit < units.len() - 1 {
        value /= 1024.0;
        unit += 1;
    }
    format!("{value:.1} {}", units[unit])
}

fn main() -> ExitCode {
    let raw: Vec<String> = std::env::args().skip(1).collect();
    let Some(command) = raw.first() else {
        eprintln!("{USAGE}");
        return ExitCode::from(2);
    };
    let args = parse_args(&raw[1..]);
    let threads: usize = args.number("threads", 0);
    if threads > 0 {
        let _ = rayon::ThreadPoolBuilder::new().num_threads(threads).build_global();
    }
    let result = match command.as_str() {
        "pack" => run_pack(),
        "encode" => run_encode(&args),
        "png" => run_png(&args),
        "scan" => run_scan(&args),
        "atlas" => run_atlas(&args),
        "quantize" => run_quantize(&args),
        "ogg" => run_ogg(&args),
        "astc" => run_astc(),
        "astc-decode" => run_astc_decode(&args),
        "version" => {
            println!("{}", env!("CARGO_PKG_VERSION"));
            Ok(())
        }
        _ => {
            eprintln!("{USAGE}");
            return ExitCode::from(2);
        }
    };
    match result {
        Ok(()) => ExitCode::SUCCESS,
        Err(message) => {
            eprintln!("error: {message}");
            ExitCode::FAILURE
        }
    }
}
