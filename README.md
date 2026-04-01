# Модуль 5: Использование инструментов отладки и оптимизации Rust

Проект: `broken-app` (исправления + оптимизации) с проверкой относительно `reference-app`.

## Исправления по замечаниям ревьюера

1. Добавлены бенчмарки после оптимизации с явным сравнением до/после:
   - `broken-app/artifacts/benchmark_before.txt`
   - `broken-app/artifacts/benchmark_after.txt`
2. Добавлена ссылка на эталон `reference-app` с commit hash.
3. Уточнено поведение TSan: предупреждения относятся к Rust test framework/std, не к коду приложения.
4. Добавлены отдельные ветки для сравнения:
   - `before-optimization`
   - `after-optimization`

## Эталон (reference-app)

- Commit hash снимка, на который велась сверка: `0f2af1bca01b6a196673e6f2bc815125dfaabe72`
- Ссылка: `https://github.com/leo-millenial/yandex_practicum_project_work_module_5/tree/0f2af1bca01b6a196673e6f2bc815125dfaabe72/reference-app`

## Коммиты и ветки для сравнения

- До оптимизаций: `0f2af1bca01b6a196673e6f2bc815125dfaabe72` (`before-optimization`)
- После оптимизаций: `465a140cbb6bdf4c38948063cbb0785640c9c7ee` (`after-optimization`)
- Compare: `https://github.com/leo-millenial/yandex_practicum_project_work_module_5/compare/0f2af1bca01b6a196673e6f2bc815125dfaabe72...465a140cbb6bdf4c38948063cbb0785640c9c7ee`

Если ветки еще не опубликованы на GitHub:

```bash
git push -u origin before-optimization
git push -u origin after-optimization
```

## Проверка корректности

- `cargo test`: 9/9 тестов проходят
- `cargo +nightly miri test`: UB не обнаружен (`broken-app/artifacts/miri_output.txt`)
- `valgrind --leak-check=full cargo test --tests`: ошибок/утечек нет (`broken-app/artifacts/valgrind_output.txt`)
- `ASan`: ошибок не найдено (`broken-app/artifacts/asan_output.txt`)

### Важно про TSan

TSan показывает 3 предупреждения, но стек указывает на `library/test` и `library/std` (`test::run_test`, `std::sync::mpmc::list`, `core::profiling`), а не на `broken-app/src/*`.

- Лог: `broken-app/artifacts/tsan_output.txt`
- Краткое пояснение: `broken-app/artifacts/sanitizer_limitation.txt`

## Бенчмарки: до/после

Источник данных:

- До: `broken-app/artifacts/benchmark_before.txt`
- После: `broken-app/artifacts/benchmark_after.txt`

| Сценарий | До | После | Ускорение |
|---|---:|---:|---:|
| `fib` | 5.2758 ms | 14.120 ns | ~373640x |
| `dedup` | 7.7453 ms | 76.552 us | ~101.2x |

## Профилирование

- `broken-app/artifacts/perf.data`
- `broken-app/artifacts/perf_report.txt`
- `broken-app/artifacts/perf_report_full.txt`
- `broken-app/artifacts/flamegraph.svg`

## Артефакты

- `broken-app/artifacts/miri_output.txt`
- `broken-app/artifacts/valgrind_output.txt`
- `broken-app/artifacts/asan_output.txt`
- `broken-app/artifacts/tsan_output.txt`
- `broken-app/artifacts/sanitizer_limitation.txt`
- `broken-app/artifacts/benchmark_before.txt`
- `broken-app/artifacts/benchmark_after.txt`
- `broken-app/artifacts/perf.data`
- `broken-app/artifacts/perf_report.txt`
- `broken-app/artifacts/perf_report_full.txt`
- `broken-app/artifacts/flamegraph.svg`
- `broken-app/artifacts/lldb_output.txt`
- `broken-app/artifacts/gdb_output.txt`
- `broken-app/artifacts/debugger/debugging_log.txt`

## Быстрый запуск проверок

Из корня репозитория:

```bash
# тесты
cargo test --manifest-path broken-app/Cargo.toml

# Miri / Valgrind / ASan / TSan (Docker)
./run_docker_analysis.sh miri
./run_docker_analysis.sh valgrind
./run_docker_analysis.sh asan
./run_docker_analysis.sh tsan

# бенчмарки
cargo bench --manifest-path broken-app/Cargo.toml

# perf + flamegraph
./run_profiling.sh
```
