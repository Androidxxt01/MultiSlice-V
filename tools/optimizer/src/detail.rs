//! Finds the damage that an average over the pixels does not show: lost texture and visible steps in soft gradients.

use rayon::prelude::*;

const WINDOW: usize = 8;
const RUN: usize = 16;
const C1: f64 = 6.5025;
const C2: f64 = 58.5225;

/// How close two images look.
#[derive(Clone, Copy, Debug)]
pub struct Detail {
    /// Average of the worst hundredth of the windows.
    pub worst: f64,
    /// Share of the soft gradients that turned into steps.
    pub steps: f64,
}

impl Detail {
    pub const PERFECT: Detail = Detail { worst: 1.0, steps: 0.0 };

    pub fn passes(&self, limits: &Limits) -> bool {
        self.worst >= limits.worst && self.steps <= limits.steps
    }
}

#[derive(Clone, Copy, Debug)]
pub struct Limits {
    pub worst: f64,
    pub steps: f64,
}

impl Limits {
    pub const PALETTE: Limits = Limits { worst: 0.955, steps: 0.04 };
    pub const TEXTURE: Limits = Limits { worst: 0.90, steps: 0.12 };
}

fn channels(pixels: &[u8], premultiplied: bool) -> Vec<[f32; 2]> {
    pixels
        .par_chunks_exact(4)
        .map(|p| {
            let light = p[0] as f32 * 0.299 + p[1] as f32 * 0.587 + p[2] as f32 * 0.114;
            let alpha = p[3] as f32;
            [if premultiplied { light } else { light * alpha / 255.0 }, alpha]
        })
        .collect()
}

fn window(a: &[[f32; 2]], b: &[[f32; 2]], width: usize, x: usize, y: usize) -> Option<f64> {
    let mut visible = 0;
    let mut sums = [[0.0f64; 5]; 2];
    for row in y..y + WINDOW {
        let from = row * width + x;
        for (p, q) in a[from..from + WINDOW].iter().zip(&b[from..from + WINDOW]) {
            if p[1] > 0.0 {
                visible += 1;
            }
            for c in 0..2 {
                let (u, v) = (p[c] as f64, q[c] as f64);
                let sum = &mut sums[c];
                sum[0] += u;
                sum[1] += v;
                sum[2] += u * u;
                sum[3] += v * v;
                sum[4] += u * v;
            }
        }
    }
    if visible < WINDOW * WINDOW / 4 {
        return None;
    }
    let n = (WINDOW * WINDOW) as f64;
    let mut lowest = 1.0f64;
    for sum in sums {
        let (ma, mb) = (sum[0] / n, sum[1] / n);
        let va = (sum[2] / n - ma * ma).max(0.0);
        let vb = (sum[3] / n - mb * mb).max(0.0);
        let shared = sum[4] / n - ma * mb;
        let value = ((2.0 * ma * mb + C1) * (2.0 * shared + C2)) / ((ma * ma + mb * mb + C1) * (va + vb + C2));
        lowest = lowest.min(value);
    }
    Some(lowest)
}

/// Whether a run of pixels is a soft gradient, and whether it became a staircase.
fn gradient(a: &[[f32; 2]], b: &[[f32; 2]], at: impl Fn(usize) -> usize) -> Option<bool> {
    let mut largest = 0.0f32;
    let mut changed = 0.0f32;
    let mut candidate_largest = 0.0f32;
    let mut flat = 0;
    for i in 1..RUN {
        let (p, q) = (at(i - 1), at(i));
        if a[p][1] < 250.0 || a[q][1] < 250.0 {
            return None;
        }
        let step = (a[q][0] - a[p][0]).abs();
        largest = largest.max(step);
        changed += a[q][0] - a[p][0];
        let moved = (b[q][0] - b[p][0]).abs();
        candidate_largest = candidate_largest.max(moved);
        if moved < 0.5 {
            flat += 1;
        }
    }
    if largest > 2.2 || changed.abs() < 4.0 {
        return None;
    }
    Some((candidate_largest > largest + 2.5 && flat > RUN / 2) || flat == RUN - 1)
}

pub fn compare(reference: &[u8], candidate: &[u8], width: usize, height: usize, premultiplied: bool) -> Detail {
    if width < RUN || height < RUN {
        return Detail::PERFECT;
    }
    let a = channels(reference, premultiplied);
    let b = channels(candidate, premultiplied);

    let mut values: Vec<f64> = (0..height / WINDOW)
        .into_par_iter()
        .flat_map_iter(|row| {
            let (a, b) = (&a, &b);
            (0..width / WINDOW).filter_map(move |column| window(a, b, width, column * WINDOW, row * WINDOW))
        })
        .collect();

    let (soft, stepped) = (0..height / 4)
        .into_par_iter()
        .map(|row| {
            let y = row * 4;
            let mut soft = 0usize;
            let mut stepped = 0usize;
            for column in 0..width / RUN {
                let x = column * RUN;
                let across = gradient(&a, &b, |i| y * width + x + i);
                let down = if y + RUN <= height { gradient(&a, &b, |i| (y + i) * width + x) } else { None };
                for found in [across, down].into_iter().flatten() {
                    soft += 1;
                    stepped += found as usize;
                }
            }
            (soft, stepped)
        })
        .reduce(|| (0, 0), |x, y| (x.0 + y.0, x.1 + y.1));

    if values.is_empty() {
        return Detail::PERFECT;
    }
    let tail = (values.len() / 100).max(1);
    if tail < values.len() {
        values.select_nth_unstable_by(tail - 1, |x, y| x.total_cmp(y));
    }
    let worst = values[..tail].iter().sum::<f64>() / tail as f64;
    let steps = if soft < 48 { 0.0 } else { stepped as f64 / soft as f64 };
    Detail { worst, steps }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn picture(width: usize, height: usize, color: impl Fn(usize, usize) -> [u8; 4]) -> Vec<u8> {
        (0..height).flat_map(|y| (0..width).map(move |x| (x, y))).flat_map(|(x, y)| color(x, y)).collect()
    }

    #[test]
    fn identical_pictures_are_perfect() {
        let a = picture(64, 64, |x, y| [(x * 3) as u8, (y * 3) as u8, 40, 255]);
        let detail = compare(&a, &a, 64, 64, false);
        assert!(detail.worst > 0.9999 && detail.steps == 0.0);
    }

    #[test]
    fn a_staircase_is_found() {
        let a = picture(256, 64, |x, _| [(x / 2) as u8 + 60; 3].map(|v| v).into_iter().chain([255]).collect::<Vec<u8>>().try_into().unwrap());
        let b = picture(256, 64, |x, _| [(x / 16 * 8) as u8 + 60; 3].into_iter().chain([255]).collect::<Vec<u8>>().try_into().unwrap());
        let detail = compare(&a, &b, 256, 64, false);
        assert!(detail.steps > 0.3, "{detail:?}");
        assert!(!detail.passes(&Limits::PALETTE));
    }

    #[test]
    fn lost_texture_is_found() {
        let a = picture(64, 64, |x, y| if (x + y) % 2 == 0 { [90, 90, 90, 255] } else { [120, 120, 120, 255] });
        let b = picture(64, 64, |_, _| [105, 105, 105, 255]);
        assert!(compare(&a, &b, 64, 64, false).worst < 0.5);
    }
}
