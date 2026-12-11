package serein.converter;

typedef ScrollVelocityKeyframe = {
    var time:Float;
    var duration:Float;
    var velocity:Float;
    var startVelocity:Null<Float>;
    var ease:String;
}

private typedef VelocitySection = {
    var start:Float;
    var duration:Float;
    var from:Float;
    var to:Float;
    var ease:String;
    var offset:Float;
}

private typedef VelocityStretch = {
    var start:Float;
    var offset:Float;
    var recovery:Null<VelocitySection>;
    var end:Float;
    var correction:Float;
}

/** Projects the song clock onto the note display without changing chart or judgement timing. */
class ScrollVelocityTimeline {
    final sections:Array<VelocitySection> = [{start: 0, duration: 0, from: 1, to: 1, ease: 'linear', offset: 0}];
    final stretches:Array<VelocityStretch> = [];
    final easeFraction:(String, Float)->Float;

    public function new(keyframes:Array<ScrollVelocityKeyframe>, easeFraction:(String, Float)->Float) {
        this.easeFraction = easeFraction;
        // The chart event queue is already in activation order. That also preserves ties.
        for (keyframe in keyframes) {
            var start = Math.max(0, keyframe.time);
            var previous = sections[sections.length - 1];
            var initial = keyframe.startVelocity ?? velocityAt(previous, start);
            sections.push({start: start, duration: keyframe.duration, from: initial, to: keyframe.velocity,
                ease: keyframe.ease, offset: offsetAt(previous, start)});
        }

        var first:Null<VelocitySection> = null;
        for (index in 1...sections.length) {
            var section = sections[index];
            if (first == null && (section.to != 1 || (section.duration > 0 && section.from != 1))) first = section;
            if (first != null && section.to == 1) {
                var end = section.start + section.duration;
                if (index + 1 < sections.length) end = Math.min(end, sections[index + 1].start);
                stretches.push({start: first.start, offset: first.offset, recovery: section, end: end,
                    correction: first.offset - offsetAt(section, end)});
                first = null;
            }
        }
        if (first != null) stretches.push({start: first.start, offset: first.offset, recovery: null,
            end: Math.POSITIVE_INFINITY, correction: 0});
    }

    function velocityAt(section:VelocitySection, time:Float):Float {
        var progress = progressAt(section, time);
        return section.from + (section.to - section.from) * progress;
    }

    function progressAt(section:VelocitySection, time:Float):Float {
        var progress = VSliceEventPayload.fraction(time, section.start, section.duration);
        return progress <= 0 || progress >= 1 ? progress : easeFraction(section.ease, progress);
    }

    function offsetAt(section:VelocitySection, time:Float):Float {
        var transitionEnd = Math.min(time, section.start + section.duration);
        var span = Math.max(0, transitionEnd - section.start);
        var integral = 0.0;
        if (span > 0) {
            var step = span / 16;
            for (i in 0...16) integral += (velocityAt(section, section.start + (i + 0.5) * step) - 1) * step;
        }
        return section.offset + integral + (section.to - 1) * Math.max(0, time - transitionEnd);
    }

    public function visualTime(time:Float):Float {
        if (time < 0) return time;
        for (stretch in stretches) {
            if (time < stretch.start) return time;
            if (time >= stretch.end) continue;
            var low = 0;
            var high = sections.length - 1;
            while (low < high) {
                var middle = (low + high + 1) >> 1;
                if (sections[middle].start <= time) low = middle;
                else high = middle - 1;
            }
            var projected = time + offsetAt(sections[low], time) - stretch.offset;
            var recovery = stretch.recovery;
            if (recovery != null && time >= recovery.start) {
                var fraction = VSliceEventPayload.fraction(time, recovery.start, stretch.end - recovery.start);
                projected += stretch.correction * easeFraction(recovery.ease, fraction);
            }
            return projected;
        }
        return time;
    }
}
