use broken_app::{algo, sum_even};
use criterion::{black_box, BatchSize, Criterion};

fn bench_sum_even(c: &mut Criterion) {
    let data: Vec<i64> = (0..50_000).collect();
    c.bench_function("sum_even", |b| b.iter(|| sum_even(black_box(&data))));
}

fn bench_fib(c: &mut Criterion) {
    c.bench_function("fib", |b| b.iter(|| algo::fast_fib(black_box(32))));
}

fn bench_dedup(c: &mut Criterion) {
    let data: Vec<u64> = (0..5_000).flat_map(|n| [n, n]).collect();
    c.bench_function("dedup", |b| {
        b.iter_batched(
            || data.clone(),
            |v| {
                let _ = algo::slow_dedup(black_box(&v));
            },
            BatchSize::SmallInput,
        )
    });
}

fn main() {
    let mut c = Criterion::default();
    bench_sum_even(&mut c);
    bench_fib(&mut c);
    bench_dedup(&mut c);
    c.final_summary();
}
