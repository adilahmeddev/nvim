require("lazy").load({ plugins = { "neotest" } })
local j = require("neotest-kotlin.junit")
local tree = j.discover(
  "Example.kt",
  [[
package sample
class Example {
  @Test fun passes() {}
  @Nested inner class More {
    @ParameterizedTest fun add(x: Int) {}
    @Disabled @Test fun later() {}
  }
}
]]
)
local group = tree:children()[1]
assert(group:data().class == "sample.Example")
local nested = group:children()[2]
assert(nested:data().class == "sample.Example$More")
local cases = j.reports(
  [[
<testcase classname="sample.Example" name="passes()"/>
<testcase name="add(1)" classname="sample.Example$More"/>
<testcase name="add(2)" classname="sample.Example$More"><failure message="2 &gt; 1">at Example.kt:7</failure></testcase>
]],
  tree,
  {}
)
assert(cases[group:children()[1]:data().id].status == "passed")
local failed = cases[nested:children()[1]:data().id]
assert(
  failed.status == "failed"
    and failed.errors[1].line == 6
    and failed.short:find("add(2)", 1, true)
)
assert(cases[nested:children()[2]:data().id].status == "skipped")
print("JUnit passed")
