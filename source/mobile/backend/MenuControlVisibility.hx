package mobile.backend;

/** Menu hints disappear after idle time and return briefly at regular intervals.
 * Input remains available independently from the drawing opacity. */
class MenuControlVisibility
{
 public var idle(default,null):Float=0;
 public function new() {}
 public function update(elapsed:Float,engaged:Bool):Float
 {
  if(engaged) idle=0;
  else if(Math.isFinite(elapsed) && elapsed>0) idle+=elapsed;
  return opacity(idle);
 }
 public static function opacity(idle:Float):Float
 {
  if(idle<=4) return 1;
  if(idle<4.5) return (4.5-idle)/0.5;
  var phase=(idle-4.5)%10;
  if(phase<7.5) return 0;
  if(phase<8) return (phase-7.5)/0.5;
  if(phase<9.5) return 1;
  return (10-phase)/0.5;
 }
}
