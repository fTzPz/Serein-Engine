package mobile.backend;

/** The classic Plus touch-button colours, shared by all fallback menu controls. */
class MobileButtonPalette
{
	public static function color(graphic:String):Int
	{
		return switch (graphic.toUpperCase())
		{
			case 'LEFT': 0xFFC24B99;
			case 'DOWN': 0xFF00FFFF;
			case 'UP': 0xFF12FA05;
			case 'RIGHT', 'A': 0xFFF9393F;
			case 'B', 'BACK': 0xFFFFAC49;
			case 'C': 0xFF44FF00;
			case 'Z': 0xFFCCB98E;
			case 'X': 0xFFB22B50;
			case 'Y': 0xFF7459CC;
			case 'I': 0xFF69E16B;
			case 'R': 0xFFFFAC49;
			default: 0xFFF5EBDD;
		};
	}
}
