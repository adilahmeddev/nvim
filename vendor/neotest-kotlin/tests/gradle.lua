local junit = require("neotest-kotlin.junit")
local root = vim.fs.normalize(vim.fn.tempname())
local dir = root .. "/lib/src/test/kotlin"
vim.fn.mkdir(dir, "p")
local function put(path, src)
  vim.fn.writefile(vim.split(src, "\n"), root .. "/" .. path)
end
put("settings.gradle", "rootProject.name='fixture'\ninclude 'lib'")
put(
  "lib/build.gradle",
  [[plugins { id 'org.jetbrains.kotlin.jvm' version '2.4.21' }
repositories { mavenCentral() }
dependencies {
  testImplementation 'org.junit.jupiter:junit-jupiter:5.12.2'
  testRuntimeOnly 'org.junit.platform:junit-platform-launcher:1.12.2'
}
test { useJUnitPlatform() }
]]
)
local code = [[package sample
import org.junit.jupiter.api.*
class Example {
  @Test fun works() {}
  @Test fun fails() { error("boom") }
  @Disabled @Test fun ignored() {}
}]]
put("lib/src/test/kotlin/Example.kt", code)
local tree = junit.discover(dir .. "/Example.kt", code)
local spec = junit.spec(tree:data(), root)
assert(spec.command[2] == ":lib:test", vim.inspect(spec))
spec.command[1] = vim.fn.exepath("gradle")
local r = vim.system(spec.command, { cwd = root, text = true }):wait(180000)
local output = root .. "/output"
vim.fn.writefile(vim.split((r.stdout or "") .. (r.stderr or ""), "\n"), output)
local cases = junit.results(spec, { code = r.code, output = output }, tree)
for i, node in ipairs(tree:children()[1]:children()) do
  local expected = ({ "passed", "failed", "skipped" })[i]
  local item = cases[node:data().id]
  assert(item and item.status == expected, vim.inspect(cases):sub(1, 800))
end
print("Gradle test passed")
