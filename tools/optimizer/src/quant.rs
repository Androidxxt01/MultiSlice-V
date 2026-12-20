use rayon::prelude::*;
use std::collections::HashMap;

const TILE_SIZE: usize = 32;
const TILE_MARGIN: f64 = 8.0;
const KMEANS_PASSES: usize = 4;

pub struct Quantized {
    pub data: Vec<u8>,
    pub colors: usize,
    pub score: f64,
}

#[derive(Clone, Copy)]
struct Color {
    key: u32,
    value: [f32; 4],
    weight: f32,
}

fn premultiply(p: &[u8]) -> [f32; 4] {
    let a = p[3] as f32 / 255.0;
    [p[0] as f32 * a, p[1] as f32 * a, p[2] as f32 * a, p[3] as f32]
}

fn unpremultiply(v: [f32; 4]) -> [u8; 4] {
    let alpha = v[3].round().clamp(0.0, 255.0);
    if alpha <= 0.0 {
        return [0, 0, 0, 0];
    }
    let a = alpha / 255.0;
    let channel = |c: f32| (c / a).round().clamp(0.0, 255.0) as u8;
    [channel(v[0]), channel(v[1]), channel(v[2]), alpha as u8]
}

fn distance(a: &[f32; 4], b: &[f32; 4]) -> f32 {
    let d0 = a[0] - b[0];
    let d1 = a[1] - b[1];
    let d2 = a[2] - b[2];
    let d3 = a[3] - b[3];
    d0 * d0 + d1 * d1 + d2 * d2 + d3 * d3
}

fn nearest(palette: &[[f32; 4]], value: &[f32; 4]) -> usize {
    let mut best = 0;
    let mut best_distance = f32::MAX;
    for (index, entry) in palette.iter().enumerate() {
        let d = distance(entry, value);
        if d < best_distance {
            best_distance = d;
            best = index;
        }
    }
    best
}

fn histogram(data: &[u8]) -> (Vec<Color>, bool) {
    let mut counts: HashMap<u32, u32> = HashMap::new();
    let mut transparent = false;
    for p in data.chunks_exact(4) {
        if p[3] == 0 {
            transparent = true;
            continue;
        }
        *counts.entry(u32::from_le_bytes([p[0], p[1], p[2], p[3]])).or_insert(0) += 1;
    }
    let mut keys: Vec<(u32, u32)> = counts.into_iter().collect();
    keys.sort_unstable_by_key(|&(key, _)| key);
    let colors = keys
        .into_iter()
        .map(|(key, count)| Color { key, value: premultiply(&key.to_le_bytes()), weight: count as f32 })
        .collect();
    (colors, transparent)
}

struct Box {
    start: usize,
    end: usize,
    priority: f32,
    axis: usize,
}

fn measure(colors: &[Color], start: usize, end: usize) -> Box {
    let mut low = [f32::MAX; 4];
    let mut high = [f32::MIN; 4];
    let mut weight = 0.0f32;
    for color in &colors[start..end] {
        for c in 0..4 {
            low[c] = low[c].min(color.value[c]);
            high[c] = high[c].max(color.value[c]);
        }
        weight += color.weight;
    }
    let mut axis = 0;
    let mut range = -1.0f32;
    for c in 0..4 {
        let r = high[c] - low[c];
        if r > range {
            range = r;
            axis = c;
        }
    }
    let priority = if end - start < 2 { -1.0 } else { range * weight.sqrt() };
    Box { start, end, priority, axis }
}

fn median_cut(colors: &mut [Color], count: usize) -> Vec<[f32; 4]> {
    let mut boxes = vec![measure(colors, 0, colors.len())];
    while boxes.len() < count {
        let Some((index, _)) = boxes.iter().enumerate().filter(|(_, b)| b.priority > 0.0).max_by(|a, b| a.1.priority.total_cmp(&b.1.priority)) else {
            break;
        };
        let target = boxes.swap_remove(index);
        let axis = target.axis;
        let slice = &mut colors[target.start..target.end];
        slice.sort_unstable_by(|a, b| a.value[axis].total_cmp(&b.value[axis]));
        let total: f32 = slice.iter().map(|c| c.weight).sum();
        let mut running = 0.0;
        let mut split = 1;
        for (i, color) in slice.iter().enumerate() {
            running += color.weight;
            if running >= total / 2.0 {
                split = (i + 1).clamp(1, slice.len() - 1);
                break;
            }
        }
        let middle = target.start + split;
        boxes.push(measure(colors, target.start, middle));
        boxes.push(measure(colors, middle, target.end));
    }
    boxes
        .iter()
        .map(|b| {
            let mut sum = [0.0f64; 4];
            let mut weight = 0.0f64;
            for color in &colors[b.start..b.end] {
                for c in 0..4 {
                    sum[c] += color.value[c] as f64 * color.weight as f64;
                }
                weight += color.weight as f64;
            }
            let w = weight.max(1e-9);
            [(sum[0] / w) as f32, (sum[1] / w) as f32, (sum[2] / w) as f32, (sum[3] / w) as f32]
        })
        .collect()
}

fn refine(colors: &[Color], palette: &mut Vec<[f32; 4]>) -> Vec<usize> {
    for _ in 0..KMEANS_PASSES {
        let assignment: Vec<usize> = colors.par_iter().map(|c| nearest(palette, &c.value)).collect();
        let mut sums = vec![[0.0f64; 5]; palette.len()];
        for (color, &index) in colors.iter().zip(assignment.iter()) {
            let w = color.weight as f64;
            for c in 0..4 {
                sums[index][c] += color.value[c] as f64 * w;
            }
            sums[index][4] += w;
        }
        for (entry, sum) in palette.iter_mut().zip(sums.iter()) {
            if sum[4] > 0.0 {
                *entry = [(sum[0] / sum[4]) as f32, (sum[1] / sum[4]) as f32, (sum[2] / sum[4]) as f32, (sum[3] / sum[4]) as f32];
            }
        }
    }
    let snapped: Vec<[f32; 4]> = palette.iter().map(|v| premultiply(&unpremultiply(*v))).collect();
    *palette = snapped;
    colors.par_iter().map(|c| nearest(palette, &c.value)).collect()
}

pub fn score(reference: &[u8], candidate: &[u8], width: usize, height: usize) -> f64 {
    let rows = (height + TILE_SIZE - 1) / TILE_SIZE;
    let columns = (width + TILE_SIZE - 1) / TILE_SIZE;
    let mut tile_error = vec![0.0f64; rows * columns];
    let mut tile_count = vec![0u32; rows * columns];
    let mut total = 0.0f64;
    let mut visible = 0u64;
    for y in 0..height {
        for x in 0..width {
            let i = (y * width + x) * 4;
            let a = &reference[i..i + 4];
            let b = &candidate[i..i + 4];
            if a[3] == 0 && b[3] == 0 {
                continue;
            }
            let pa = premultiply(a);
            let pb = premultiply(b);
            let error = distance(&pa, &pb) as f64 / 4.0;
            total += error;
            visible += 1;
            let tile = (y / TILE_SIZE) * columns + x / TILE_SIZE;
            tile_error[tile] += error;
            tile_count[tile] += 1;
        }
    }
    if visible == 0 {
        return f64::INFINITY;
    }
    let psnr = |mse: f64| if mse <= 0.0 { f64::INFINITY } else { 10.0 * (255.0f64 * 255.0 / mse).log10() };
    let overall = psnr(total / visible as f64);
    let enough = (TILE_SIZE * TILE_SIZE / 8) as u32;
    let mut worst_mse = -1.0f64;
    for (error, &count) in tile_error.iter().zip(tile_count.iter()) {
        if count >= enough {
            worst_mse = worst_mse.max(error / count as f64);
        }
    }
    if worst_mse < 0.0 {
        return overall;
    }
    overall.min(psnr(worst_mse) + TILE_MARGIN)
}

pub fn quantize(data: &[u8], width: usize, height: usize, colors: usize) -> Option<Quantized> {
    let (mut unique, transparent) = histogram(data);
    let room = colors.clamp(2, 256) - transparent as usize;
    if unique.len() <= room || unique.is_empty() {
        return None;
    }
    let mut palette = median_cut(&mut unique, room);
    let assignment = refine(&unique, &mut palette);
    let lookup: HashMap<u32, [u8; 4]> = unique.iter().zip(assignment.iter()).map(|(c, &i)| (c.key, unpremultiply(palette[i]))).collect();
    let mut output = Vec::with_capacity(data.len());
    for p in data.chunks_exact(4) {
        if p[3] == 0 {
            output.extend_from_slice(&[0, 0, 0, 0]);
        } else {
            let key = u32::from_le_bytes([p[0], p[1], p[2], p[3]]);
            output.extend_from_slice(&lookup[&key]);
        }
    }
    let used = palette.len() + transparent as usize;
    let quality = score(data, &output, width, height);
    Some(Quantized { data: output, colors: used, score: quality })
}

pub fn ladder(max_colors: usize, min_colors: usize) -> Vec<usize> {
    let mut steps = Vec::new();
    let mut colors = max_colors.clamp(2, 256);
    let floor = min_colors.clamp(2, colors);
    while colors >= floor {
        steps.push(colors);
        if colors == floor {
            break;
        }
        colors = (colors / 2).max(floor);
    }
    steps
}
