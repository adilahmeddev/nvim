# neotest-kotlin: JUnit and kotlin.test

- **Upstream:** [codymikol/neotest-kotlin](https://github.com/codymikol/neotest-kotlin), MIT-style licence, last commit 13 December 2026
- **Route:** vendored at `vendor/neotest-kotlin/`, unmodified upstream `915637e` so far. Upstream is active and lists JUnit on its roadmap, so check what it has shipped, and refresh the copy, before starting
- **Parity plan:** Phase 3, where Kotlin tests currently run as Gradle tasks through overseer

## Gap

The adapter's roadmap ticks Gradle and most Kotest spec styles: DescribeSpec, FunSpec, AnnotationSpec, FreeSpec, StringSpec, WordSpec, ShouldSpec, ExpectSpec and FeatureSpec. Unticked are JUnit, `kotlin.test`, Maven and Kotest's BehaviorSpec.

A project whose tests are `@Test` functions therefore shows nothing in the test tree, which is the common case for Android and plain JVM modules.

## Expected behaviour

1. `@Test` functions from JUnit 4, JUnit 5 and `kotlin.test` appear in the test tree (`<leader>ns`). Classes are groups, functions are tests, and `@Nested` classes nest.
2. Run nearest (`<leader>nr`) runs one function, run on a class runs that class, and run file runs every class in the file. Each maps to a Gradle `--tests` filter that selects exactly that scope.
3. In a multi-module Gradle build, the test task of the module that owns the file is used.
4. In an Android module, the JVM unit-test task for the debug variant is used.
5. Results are read from Gradle's JUnit XML reports. Each test reports passed, failed or skipped, with a gutter mark.
6. A failing test carries its assertion message and stack trace, and jumping to the failure lands on the failing line in the test.
7. A parameterised test is one entry in the tree. It fails if any invocation fails, and its output names the failing invocations.
8. `@Disabled` and `@Ignore` tests report as skipped.
9. A build or compile failure fails the run visibly with Gradle's error. It is never reported as "no tests found".
10. Kotest specs behave as they do today.

## Not in scope

- Android instrumented tests, which need a device or emulator.
- Maven.
- Kotest BehaviorSpec.
- Debugging a test. Kotlin debugging stays in the IDE under the parity plan.
