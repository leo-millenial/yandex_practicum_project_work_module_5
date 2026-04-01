# Модуль 5: Инструменты отладки и оптимизации Rust

---

Этот проект демонстрирует:
1. **Обнаружение багов** с помощью Miri (UB) и Valgrind (память)
2. **Обнаружение гонок** с помощью ThreadSanitizer
3. **Отладка логических ошибок** с помощью LLDB и GDB
4. **Профилирование** с помощью Linux `perf` и flamegraph
5. **Бенчмаркинг** с помощью Criterion
6. **Алгоритмическая оптимизация** — замена O(2ⁿ) и O(n²) на O(n)

---

## Найденные и исправленные баги

| # | Баг | Место | Серьёзность | Инструмент |
|---|-----|-------|-------------|------------|
| 1 | Off-by-one в `sum_even` — выход за границы | `src/lib.rs:5` | **UB/Crash** | Miri, LLDB |
| 2 | Утечка памяти `Box::leak` в `leak_buffer` | `src/lib.rs:11` | Утечка памяти | Valgrind |
| 3 | `average_positive` делит на ВСЕ элементы | `src/lib.rs:20` | Логическая ошибка | LLDB |
| 4 | Гонка данных на `static mut COUNTER` | `src/concurrency.rs:5` | **Гонка** | TSan, GDB |
| 5 | `normalize` не обрабатывает табы и несколько пробелов | `src/lib.rs:15` | Логическая ошибка | Тесты |
| 6 | `slow_fib` — O(2ⁿ) экспоненциальная рекурсия | `src/algo.rs:15` | **Медленно** | Бенчмарки |
| 7 | `slow_dedup` — O(n²) наивное обнаружение | `src/algo.rs:3` | **Медленно** | Бенчмарки |

---

## Инструменты и окружение

### Docker-окружение

Все анализы выполняются внутри Docker-контейнера `rust-debug-env`:

```bash
docker build -t rust-debug-env .
docker run --privileged --rm -v $(pwd)/broken-app:/app rust-debug-env <команда>
```

Образ включает:
- Rust nightly toolchain с `miri`
- Valgrind 3.24
- Linux `perf` tools
- `cargo-flamegraph`

### Готовые скрипты

```bash
# Miri, Valgrind, ASan, TSan
./run_docker_analysis.sh <miri|valgrind|asan|tsan>

# perf + flamegraph
./run_profiling.sh
```

---

## Результаты динамического анализа

### Miri (Undefined Behavior)

```bash
./run_docker_analysis.sh miri
```

**Результат:** Все 9 тестов проходят, 0 UB обнаружено

Miri подтвердил:
- Off-by-one в `sum_even` вызывал выход за границы массива
- `use_after_free` (удалён из кода) — читал освобождённую память
- После исправлений все операции имеют определённое поведение

### Valgrind (Ошибки памяти)

```bash
./run_docker_analysis.sh valgrind
```

**Результат:** Все 9 тестов проходят, 0 ошибок памяти

```
==134== Memcheck, a memory error detector
==134== Using Valgrind-3.24.0 and LibVEX
==134== Command: cargo test --tests
...
running 9 tests
test average_positive_empty ... ok
test averages_only_positive ... ok
test counts_non_zero_bytes ... ok
test dedup_preserves_uniques ... ok
test fib_small_numbers ... ok
test normalize_handles_whitespace ... ok
test normalize_simple ... ok
test sums_even_numbers ... ok
test race_increment_is_correct ... ok

test result: ok. 9 passed
```

Полный лог: `artifacts/valgrind_output.txt`

### Санitizer'ы (ASan/TSan)

ASan и TSan работают в Docker-окружении:

```bash
./run_docker_analysis.sh asan
./run_docker_analysis.sh tsan
```

**ASan результат:** 9/9 тестов, 0 ошибок  
**TSan результат:** 9/9 тестов, 3 warnings (все в test framework Rust, не в коде приложения)

TSan требует флаг `-Cunsafe-allow-abi-mismatch=sanitizer` из-за несовместимости стандартной библиотеки.

См. `broken-app/artifacts/sanitizer_limitation.txt` для подробностей.

---

## Профилирование производительности

### Алгоритмические оптимизации

| Функция | До (медленная версия) | После (оптимизированная) | Ускорение |
|---------|----------------------|-------------------------|-----------|
| `fib(32)` | 5.4 мс (O(2ⁿ) рекурсия) | 13 нс (O(n) итерация) | **~411 000x** |
| `dedup` (2000→10000 эл.) | 767 мкс (O(n²) наивный) | 71.6 мкс (O(n) HashSet) | **~53x*** |
| `sum_even` | UB off-by-one | 7 мкс (безопасный итератор) | **— (исправлен UB)** |

*нормализованное ускорение с учётом 5× разницы в размере входных данных

### Mетрики Miri (UB проверка)

- **До исправления:** Miri обнаружил UB при каждом запуске тестов
- **После исправления:** 9/9 тестов проходят, 0 UB

### Метрики Valgrind (память)

- **До:** Утечка 48 байт в `leak_buffer`
- **После:** 0 утечек, все тесты проходят

### Метрики TSan (гонки)

- **До:** Data race на `static mut COUNTER`
- **После:** 0 гонок, потокобезопасная атомика

### Flamegraph

Генерируется через `perf` + `cargo-flamegraph` в Docker:

```bash
./run_profiling.sh
```

Результат:
- `broken-app/artifacts/perf.data` — сырые данные perf (бинарные)
- `broken-app/artifacts/flamegraph.svg` — визуализация

> **Примечание:** На aarch64 (virtiofs) `perf` может показывать ошибки unwinding,
> что препятствует разрешению Rust-символов. Flamegraph показывает доминирование
> накладных расходов ядра/fork для коротких бенчмарков.

---

## Результаты тестов

### broken-app (исправлен)

```
running 9 tests
test average_positive_empty .... ok
test averages_only_positive .... ok
test counts_non_zero_bytes .... ok
test dedup_preserves_uniques .... ok
test fib_small_numbers .... ok
test normalize_handles_whitespace .... ok
test normalize_simple .... ok
test sums_even_numbers .... ok
test race_increment_is_correct .... ok

test result: ok. 9 passed
```

### reference-app (базовая корректная реализация)

```
running 7 tests
test averages_only_positive .... ok
test counts_non_zero_bytes .... ok
test dedup_preserves_uniques .... ok
test fib_small_numbers .... ok
test normalize_simple .... ok
test sums_even_numbers .... ok
test word_count_is_correct .... ok

test result: ok. 7 passed
```

---

## Артефакты

| Файл | Описание |
|------|----------|
| `artifacts/miri_output.txt` | Полный лог выполнения Miri |
| `artifacts/valgrind_output.txt` | Полный лог выполнения Valgrind |
| `artifacts/sanitizer_limitation.txt` | Результаты ASan/TSan (работают, 3 warnings в framework) |
| `artifacts/perf.data` | Сырые данные `perf` (бинарные) |
| `artifacts/perf_report.txt` | Краткий отчёт `perf report` |
| `artifacts/perf_report_full.txt` | Полный отчёт `perf report` с символами |
| `artifacts/flamegraph.svg` | Визуализация flamegraph |
| `artifacts/benchmark_before.txt` | Базовые бенчмарки Criterion |
| `artifacts/benchmark_after.txt` | Бенчмарки после оптимизации |
| `artifacts/debugger/debugging_log.txt` | Лог отладочных сессий LLDB/GDB |
| `artifacts/lldb_output.txt` | LLDB сессия в Docker |
| `artifacts/gdb_output.txt` | GDB сессия в Docker |
| `artifacts/debugger/lldb_sum_even_offbyone.txt` | LLDB сессия — off-by-one в sum_even |

---

## Отладка с LLDB/GDB

Для обнаружения логических ошибок использовался отладчик:

### LLDB (macOS, arm64)

```bash
# Запуск отладки
lldb target/debug/demo

# Точки останова
(lldb) breakpoint set --name sum_even
(lldb) breakpoint set --name average_positive
(lldb) breakpoint set --name normalize

# Запуск
(lldb) run

# Пошаговое выполнение
(lldb) next
(lldb) print i
(lldb) print values
```

### GDB (Docker, Linux)

```bash
# В Docker
docker run --privileged --rm -v $(pwd):/app rust-debug-env gdb ./target/debug/demo

# Точки останова
(gdb) break sum_even
(gdb) break average_positive
(gdb) run

# Просмотр переменных
(gdb) print values
(gdb) print i
(gdb) backtrace
```

### Ключевые исправления

### 1. `sum_even` — UB off-by-one

```rust
// ДО (UB — off-by-one)
pub fn sum_even(values: &[i64]) -> i64 {
    let mut sum = 0i64;
    for i in 0..=values.len() {  // = вызывает выход за границы
        if values[i] % 2 == 0 { sum += values[i]; }
    }
    sum
}

// ПОСЛЕ (безопасно — итератор)
pub fn sum_even(values: &[i64]) -> i64 {
    values.iter().copied().filter(|v| v % 2 == 0).sum()
}
```

### 2. `leak_buffer` — утечка памяти

```rust
// ДО (утекает — Box::leak)
pub fn leak_buffer(input: &[u8]) -> usize {
    let data = input.to_vec();
    let boxed = Box::new(data);
    Box::leak(boxed);  // память никогда не освобождается
    input.iter().filter(|b| **b != 0).count()
}

// ПОСЛЕ (нет утечки)
pub fn leak_buffer(input: &[u8]) -> usize {
    input.iter().filter(|b| **b != 0).count()
}
```

### 3. `average_positive` — неправильный делитель

```rust
// ДО (делит на ВСЕ элементы)
pub fn average_positive(values: &[i64]) -> f64 {
    let sum: i64 = values.iter().sum();
    let count = values.len() as i64;  // неправильно!
    sum as f64 / count as f64
}

// ПОСЛЕ (только положительные)
pub fn average_positive(values: &[i64]) -> f64 {
    let positives: Vec<i64> = values.iter().copied().filter(|v| *v > 0).collect();
    if positives.is_empty() { return 0.0; }
    let sum: i64 = positives.iter().sum();
    sum as f64 / positives.len() as f64
}
```

### 4. `use_after_free` — полностью удалён

```rust
// УДАЛЁН — был UB, безопасная замена не нужна
```

### 5. `concurrency.rs` — гонка данных

```rust
// ДО (UB — гонка данных)
static mut COUNTER: u64 = 0;
unsafe { COUNTER += 1; }

// ПОСЛЕ (безопасно — атомик)
use std::sync::atomic::{AtomicU64, Ordering};
static COUNTER: AtomicU64 = AtomicU64::new(0);
COUNTER.fetch_add(1, Ordering::SeqCst);
```

### 6. `normalize` — обработка пробельных символов

```rust
// ДО (удаляет только одиночные пробелы)
pub fn normalize(text: &str) -> String {
    let mut result = String::new();
    let mut last_was_space = false;
    for ch in text.chars() {
        if ch == ' ' {
            if !last_was_space { result.push(ch); }
            last_was_space = true;
        } else {
            result.push(ch);
            last_was_space = false;
        }
    }
    result
}

// ПОСЛЕ (обрабатывает табы и несколько пробелов)
pub fn normalize(text: &str) -> String {
    text.split_whitespace().collect::<Vec<_>>().join(" ")
}
```

### 7. `slow_fib` → `fast_fib` — O(2ⁿ) → O(n)

```rust
// ДО: экспоненциальная рекурсия
pub fn slow_fib(n: u64) -> u64 {
    match n {
        0 => 0,
        1 => 1,
        _ => slow_fib(n - 1) + slow_fib(n - 2),  // O(2^n)
    }
}

// ПОСЛЕ: линейная итерация
pub fn fast_fib(n: u64) -> u64 {
    match n {
        0 => 0,
        1 => 1,
        _ => {
            let mut a = 0;
            let mut b = 1;
            for _ in 2..=n {
                let next = a + b;
                a = b;
                b = next;
            }
            b
        }
    }
}
```

### 8. `slow_dedup` → `fast_dedup` — O(n²) → O(n)

```rust
// ДО: наивное обнаружение дублей
pub fn slow_dedup(values: &[u64]) -> Vec<u64> {
    let mut result = Vec::new();
    for i in 0..values.len() {
        let mut is_duplicate = false;
        for j in 0..i {  // O(n²)
            if values[i] == values[j] {
                is_duplicate = true;
                break;
            }
        }
        if !is_duplicate {
            result.push(values[i]);
        }
    }
    result.sort_unstable();
    result
}

// ПОСЛЕ: HashSet для O(n)
pub fn fast_dedup(values: &[u64]) -> Vec<u64> {
    let mut seen = HashSet::with_capacity(values.len());
    let mut out = Vec::with_capacity(values.len());
    for &v in values {
        if seen.insert(v) {
            out.push(v);
        }
    }
    out.sort_unstable();
    out
}
```

---

### Отсутствие нового UB/утечек

После всех исправлений:
- **Miri:** 9/9 тестов проходят, 0 UB
- **Valgrind:** 0 утечек памяти
- **TSan:** 0 гонок данных

---

## Запуск тестов

```bash
# Локально (macOS/Linux с nightly)
cargo +nightly miri test
cargo test

# В Docker
docker run --rm -v $(pwd):/app rust-debug-env sh -c "cd /app && cargo miri test"
docker run --rm -v $(pwd):/app rust-debug-env sh -c "cd /app && cargo test"
docker run --rm -v $(pwd):/app rust-debug-env sh -c "cd /app && cargo valgrind test"
```

---

## Бенчмаркинг

```bash
# Запустить criterion бенчмарки
cargo bench

# Сравнение с базовыми замерами (до оптимизации)
cat artifacts/benchmark_before.txt
```

---

## Структура проекта

```
.
├── Dockerfile                    # Docker-образ с отладочными инструментами
├── run_docker_analysis.sh       # Обёртка для Miri/Valgrind/ASan/TSan
├── run_profiling.sh              # Обёртка для perf + flamegraph
├── broken-app/
│   ├── Cargo.toml
│   ├── src/
│   │   ├── lib.rs               # Исправленные баги
│   │   ├── concurrency.rs        # Исправленная гонка данных
│   │   ├── algo.rs              # Оптимизированные алгоритмы
│   │   └── bin/demo.rs
│   ├── tests/integration.rs      # Регрессионные тесты
│   ├── benches/criterion.rs      # Criterion бенчмарки
│   └── artifacts/               # Все результаты анализа
└── reference-app/                # Корректная эталонная реализация
```
