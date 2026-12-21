use rayon::prelude::*;
use std::f32::consts::PI;

const LOBES: f32 = 3.0;

fn sinc(x: f32) -> f32 {
    if x.abs() < 1e-6 {
        1.0
    } else {
        let v = PI * x;
        v.sin() / v
    }
}

fn lanczos(x: f32) -> f32 {
    if x.abs() >= LOBES {
        0.0
    } else {
        sinc(x) * sinc(x / LOBES)
    }
}

struct Weights {
    start: Vec<usize>,
    values: Vec<Vec<f32>>,
}

/// Lanczos-3 weights for every output position, widened when shrinking so every source pixel counts.
fn weights(source: usize, target: usize) -> Weights {
    let scale = source as f32 / target as f32;
    let support = LOBES * scale.max(1.0);
    let stretch = 1.0 / scale.max(1.0);
    let mut start = Vec::with_capacity(target);
    let mut values = Vec::with_capacity(target);
    for i in 0..target {
        let center = (i as f32 + 0.5) * scale;
        let first = ((center - support).floor().max(0.0)) as usize;
        let last = ((center + support).ceil() as usize).min(source);
        let mut row: Vec<f32> = (first..last).map(|j| lanczos((j as f32 + 0.5 - center) * stretch)).collect();
        let total: f32 = row.iter().sum();
        if total.abs() > 1e-6 {
            row.iter_mut().for_each(|w| *w /= total);
        }
        start.push(first);
        values.push(row);
    }
    Weights { start, values }
}

/// Shrinks or grows RGBA pixels with a Lanczos-3 filter on premultiplied alpha, so transparent edges do not
/// pick up dark fringes. Rows and columns run on every core.
pub fn resize_rgba(data: &[u8], width: usize, height: usize, new_width: usize, new_height: usize) -> Vec<u8> {
    let premultiplied: Vec<f32> = data
        .par_chunks_exact(4)
        .flat_map_iter(|p| {
            let a = p[3] as f32 / 255.0;
            [p[0] as f32 * a, p[1] as f32 * a, p[2] as f32 * a, p[3] as f32]
        })
        .collect();

    let horizontal = weights(width, new_width);
    let mut wide = vec![0.0f32; new_width * height * 4];
    wide.par_chunks_exact_mut(new_width * 4).enumerate().for_each(|(y, out)| {
        let row = &premultiplied[y * width * 4..(y + 1) * width * 4];
        for x in 0..new_width {
            let first = horizontal.start[x];
            let mut sum = [0.0f32; 4];
            for (k, w) in horizontal.values[x].iter().enumerate() {
                let i = (first + k) * 4;
                sum[0] += row[i] * w;
                sum[1] += row[i + 1] * w;
                sum[2] += row[i + 2] * w;
                sum[3] += row[i + 3] * w;
            }
            out[x * 4..x * 4 + 4].copy_from_slice(&sum);
        }
    });
    drop(premultiplied);

    let vertical = weights(height, new_height);
    let mut output = vec![0u8; new_width * new_height * 4];
    output.par_chunks_exact_mut(new_width * 4).enumerate().for_each(|(y, out)| {
        let first = vertical.start[y];
        for x in 0..new_width {
            let mut sum = [0.0f32; 4];
            for (k, w) in vertical.values[y].iter().enumerate() {
                let i = ((first + k) * new_width + x) * 4;
                sum[0] += wide[i] * w;
                sum[1] += wide[i + 1] * w;
                sum[2] += wide[i + 2] * w;
                sum[3] += wide[i + 3] * w;
            }
            let alpha = sum[3].round().clamp(0.0, 255.0);
            let pixel = &mut out[x * 4..x * 4 + 4];
            if alpha <= 0.0 {
                pixel.copy_from_slice(&[0, 0, 0, 0]);
                continue;
            }
            let a = alpha / 255.0;
            pixel[0] = (sum[0] / a).round().clamp(0.0, 255.0) as u8;
            pixel[1] = (sum[1] / a).round().clamp(0.0, 255.0) as u8;
            pixel[2] = (sum[2] / a).round().clamp(0.0, 255.0) as u8;
            pixel[3] = alpha as u8;
        }
    });
    output
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn keeps_flat_colors() {
        let data: Vec<u8> = (0..64 * 64).flat_map(|_| [200u8, 100, 50, 255]).collect();
        let out = resize_rgba(&data, 64, 64, 17, 9);
        assert_eq!(out.len(), 17 * 9 * 4);
        assert!(out.chunks_exact(4).all(|p| p == [200, 100, 50, 255]));
    }

    #[test]
    fn transparent_stays_clean() {
        let data: Vec<u8> = (0..32 * 32).flat_map(|i| if i % 32 < 16 { [255u8, 0, 0, 255] } else { [0u8, 255, 0, 0] }).collect();
        let out = resize_rgba(&data, 32, 32, 8, 8);
        for p in out.chunks_exact(4) {
            assert!(p[3] == 0 || p[1] < 40, "green leaked from transparent pixels: {p:?}");
        }
    }
}
