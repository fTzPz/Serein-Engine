package states.editors;

/** Backwards route for the former text replacement tool.
 * Lua programs cannot be ported by removing p(), tr() or math.rad() wrappers.
 * Existing routes now open the validated chart converter instead.
 */
class ModchartConverterState extends ChartConverterState {}
