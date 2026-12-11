package backend.serein3d;

#if SEREIN_3D
import away3d.animators.data.Skeleton;
import away3d.animators.data.SkeletonPose;
import away3d.animators.IAnimator;
import away3d.animators.nodes.SkeletonClipNode;
import away3d.animators.states.SkeletonClipState;

/** Validate the rig relationship before a clip can reach the renderer. */
@:access(away3d.animators.nodes.AnimationNodeBase)
class SceneModelAnimation
{
    public static function validateHierarchy(text:String, skeleton:Skeleton):Void
    {
        if (skeleton == null || skeleton.numJoints == 0) throw 'Model has no skeleton for external animation';
        var clean = ~/\/\/[^\r\n]*/g.replace(text, '');
        var block = ~/\bhierarchy\s*\{([^{}]*)\}/;
        if (!block.match(clean)) throw 'MD5 animation has no hierarchy';
        var joints:Array<{name:String, parent:Int}> = [];
        var entry = ~/"([^"\r\n]+)"\s+(-?\d+)\s+\d+\s+\d+/g;
        var remainder = entry.map(block.matched(1), function(match) {
            joints.push({name:match.matched(1), parent:Std.parseInt(match.matched(2))});
            return '';
        });
        if (StringTools.trim(remainder) != '' || joints.length != skeleton.numJoints)
            throw 'MD5 animation joint count does not match the model';
        for (index in 0...joints.length)
        {
            var expected = skeleton.joints[index];
            if (joints[index].name != expected.name || joints[index].parent != expected.parentIndex)
                throw 'MD5 animation rig mismatch at joint ' + index + ': expected ' + expected.name;
        }
    }

    public static function configure(clip:SkeletonClipNode, definition:Dynamic, skeleton:Skeleton):Void
    {
        if (clip == null || clip.frames.length < 2) throw 'MD5 animation needs at least two frames';
        for (frame in clip.frames)
        {
            if (frame.jointPoses.length != skeleton.numJoints) throw 'MD5 animation frame has an incompatible joint count';
            for (pose in frame.jointPoses)
            {
                if (pose == null || !Math.isFinite(pose.translation.x) || !Math.isFinite(pose.translation.y)
                    || !Math.isFinite(pose.translation.z) || !Math.isFinite(pose.orientation.x)
                    || !Math.isFinite(pose.orientation.y) || !Math.isFinite(pose.orientation.z)
                    || !Math.isFinite(pose.orientation.w)) throw 'MD5 animation contains a non-finite joint pose';
            }
        }
        clip.name = definition.name;
        clip.looping = definition.loop;
        clip.stitchFinalFrame = definition.stitchFinalFrame;
        if (clip.totalDuration <= 0) throw 'MD5 animation has no playable duration';
        // Away3D's default clip state strips the root translation and integrates
        // it into the mesh transform. Scene playback is absolute song time, so
        // keep the authored translation in the skeleton instead: seeking then
        // produces the same pose and cannot change stage/model placement.
        clip._stateConstructor = cast SceneSkeletonClipState.new;
    }
}

private class SceneSkeletonClipState extends SkeletonClipState
{
    public function new(animator:IAnimator, clip:SkeletonClipNode) super(animator, clip);

    override public function getSkeletonPose(skeleton:Skeleton):SkeletonPose
    {
        var pose = super.getSkeletonPose(skeleton);
        if (pose.jointPoses.length > 0)
        {
            var first = currentPose.jointPoses[0].translation;
            var second = nextPose.jointPoses[0].translation;
            var target = pose.jointPoses[0].translation;
            var weight = blendWeight;
            target.x = first.x + (second.x - first.x) * weight;
            target.y = first.y + (second.y - first.y) * weight;
            target.z = first.z + (second.z - first.z) * weight;
        }
        return pose;
    }
}
#end
