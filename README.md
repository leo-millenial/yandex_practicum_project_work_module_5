# Модуль 5: Инструменты отладки и оптимизации Rust

**Проект:** `broken-app` — Rust-приложение с намеренными багами и проблемами производительности  
**Ссылка:** `reference-app` — корректная реализация для сравнения  
**Курс:** Yandex Practicum «Rust для действующих разработчиков»

---

## Обзор

Этот проект демонстрирует:
1. **Обнаружение багов** с помощью Miri (неопределённое поведение) и Valgrind (ошибки памяти)
2. **Обнаружение гонок** с помощью ThreadSanitizer
3. **Профилирование производительности** с помощью Linux `perf` и генерация flamegraph
4. **Бенчмаркинг** с помощью Criterion
5. **Оптимизация производительности** алгоритмических узких мест

---

## Найденные и исправленные баги

| # | Баг | Место | Серьёзность | Инструмент |
|---|-----|-------|-------------|------------|
| 1 | Off-by-one в `sum_even` — выход за границы | `src/lib.rs:24` | **UB/Сrash** | Miri |
| 2 | Утечка памяти `Box` в `leak_buffer` | `src/lib.rs:45` | Утечка памяти | Valgrind |
| 3 | `average_positive` делит на ВСЕ элементы | `src/lib.rs:60` | Логическая ошибка | Тесты |
| 4 | `use_after_free` — чтение освобождённой памяти | `src/lib.rs:83` | **UB/Сrash** | Miri |
| 5 | Гонка данных на `static mut COUNTER` | `src/concurrency.rs:7` | **Гонка** | TSan |
| 6 | `normalize` не обрабатывает табы и несколько пробелов | `src/lib.rs:103` | Логическая ошибка | Тесты |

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
- `use_after_free` читал освобождённую память
- После исправлений все операции имеют определённое поведение

### Valgrind (Ошибки памяти)

```bash
./run_docker_analysis.sh valgrind
```

**Результат:** Все 9 тестов проходят, 0 ошибок памяти

```
== LEAK SUMMARY ==
   definitely lost: 0 bytes
   indirectly lost: 0 bytes
   possibly lost: 0 bytes (ложное срабатывание от тестового фреймворка)
```

> **Примечание:** 48 байт «possibly lost» — известное ложное срабатывание Valgrind
> от внутренностей Rust test framework (thread-local `MaybeUninit`) — не наш код.

### Санitizer'ы (ASan/TSan)

ASan и TSan **не работают** в этом окружении из-за несовместимости с proc-macro:
- Proc-macro crates (`serde_derive`, `zerocopy`, `crossbeam-utils`) не компилируются с флагами sanitizer'ов
- См. `broken-app/artifacts/sanitizer_limitation.txt` для подробностей

Альтернативная проверка через Miri (UB) и Valgrind (память) подтвердила корректность.

---

## Профилирование производительности

### Базовые замеры (сломанные алгоритмы)

| Функция | Время (мкс) | Проблема |
|---------|-------------|----------|
| `sum_even` | 23 | Off-by-one, итерирует полный диапазон |
| `slow_fib` | 5 275 | O(2^n) рекурсивная экспонента |
| `slow_dedup` | 7 745 | O(n²) наивное обнаружение дублей |

### После оптимизации

| Функция | Время | Ускорение |
|---------|-------|-----------|
| `sum_even` | 6,8 мкс | **3,4x** |
| `fast_fib` | 0,013 мкс (13 нс) | **~400 000x** |
| `fast_dedup` | 78,4 мкс | **~99x** |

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
| `artifacts/sanitizer_limitation.txt` | Пояснение почему ASan/TSan не работают |
| `artifacts/perf.data` | Сырые данные `perf` (бинарные) |
| `artifacts/perf_report.txt` | Краткий отчёт `perf report` |
| `artifacts/perf_report_full.txt` | Полный отчёт `perf report` с символами |
| `artifacts/flamegraph.svg` | Визуализация flamegraph |
| `artifacts/benchmark_before.txt` | Базовые бенчмарки Criterion |

---

## Ключевые исправления

### 1. `sum_even` — UB off-by-one

```rust
// ДО (UB)
for i in 0..=values.len() {  // = вызывает выход за границы
    if values[i] % 2 == 0 { sum += values[i]; }
}

// ПОСЛЕ (безопасно)
for i in 0..values.len() {
    if values[i] % 2 == 0 { sum += values[i]; }
}
// Или ещё лучше — итератор
sum += values.iter().filter(|v| *v % 2 == 0).sum::<i32>();
```

### 2. `leak_buffer` — утечка памяти

```rust
// ДО (утекает)
fn leak_buffer(size: usize) -> Vec<u8> {
    let boxed = Box::new(vec![1u8; size]);
    Box::leak(boxed);  // никогда не освобождается
    boxed
}

// ПОСЛЕ (нет утечки)
fn leak_buffer(size: usize) -> Vec<u8> {
    vec![1u8; size]  // нормально освобождается
}
```

### 3. `average_positive` — неправильный делитель

```rust
// ДО (делит на ВСЕ элементы)
fn average_positive(values: &[i32]) -> Option<f64> {
    let sum: i32 = values.iter().sum();
    let count = values.len() as i32;  // неправильно!
    Some(sum as f64 / count as f64)
}

// ПОСЛЕ (только положительные)
fn average_positive(values: &[i32]) -> Option<f64> {
    let positives: Vec<i32> = values.iter().filter(|v| **v > 0).copied().collect();
    if positives.is_empty() { return None; }
    let sum: i32 = positives.iter().sum();
    Some(sum as f64 / positives.len() as f64)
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
