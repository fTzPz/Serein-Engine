package backend;

import objects.Character;
import objects.Note;

/** Character animation marks preserved by the V-Slice chart converter. */
class PSliceNoteAnimations
{
    /**
     * FunkinCrew PicoPlayerBaseCharacter.onNoteHit treats `cheer` as a distinct
     * animation, resets holdTimer and skips directional singing. Serein's
     * specialAnim lifecycle releases it when its animation finishes.
     * See validation/cheer-primary-provenance.json for the exact input source.
     */
    public static function tryCheer(note:Note, character:Character):Bool
    {
        if (note != null && character != null && note.codenameLine < 0
            && !note.noAnimation && note.noteType == 'cheer'
            && character.hasAnimation('cheer'))
        {
            character.holdTimer = 0;
            character.heyTimer = 0;
            character.playAnim('cheer', true);
            character.specialAnim = true;
            return true;
        }
        return false;
    }
}
