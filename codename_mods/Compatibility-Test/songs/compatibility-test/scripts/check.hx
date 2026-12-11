// Basic Codename callbacks, run through the compatibility layer.
function create() {
 trace("Codename chart and XML loaded");
}
function postCreate() {
 trace("Player character: " + strumLines.members[1].characters[0].curCharacter);
}
function beatHit(beat:Int) {
 if (beat % 4 == 0) floor.alpha = 0.75;
 else floor.alpha = 1;
}
