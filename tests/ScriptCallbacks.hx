import crowplexus.iris.Iris;
import crowplexus.iris.IrisConfig;
import tea.SScript;

/** Isolated interpreter tests. No external mods or platform APIs are executed. */
class ScriptCallbacks {
    static function main() {
        var source = 'var total = 0; function onVSliceEvent(name, json, time) { if (name == "pulse") total += time; return total; }';
        var iris = new Iris(source, new IrisConfig("serein-test.hscript", false, false));
        iris.execute();
        var tea = new SScript("", false, false);
        tea.doString(source, "serein-test.sscript");
        for (tick in [1, 2]) {
            var args:Array<Dynamic> = ["pulse", "{}", tick];
            var expected = tick == 1 ? 1 : 3;
            var a = iris.call("onVSliceEvent", args);
            var b = tea.call("onVSliceEvent", args);
            if (a == null || a.returnValue != expected) throw "Iris callback result mismatch";
            if (!b.succeeded || b.returnValue != expected) throw "Tea callback result mismatch";
        }
        tea.destroy();
        iris.destroy();
        Sys.println("PASS: HScript Iris and Tea 7.7.0 execute stateful onVSliceEvent callbacks");
    }
}
