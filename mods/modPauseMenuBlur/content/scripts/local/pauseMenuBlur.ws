// Pause Menu Blur: native blur + stock 75% dimming behind the pause menu.
// Annotation-only: no game scripts are replaced, so other mods that ship
// their own copies of playerInput.ws, player.ws, etc. do not conflict.
// Requires the game's Blur graphics option to be enabled.

// ---------------------------------------------------------------------------
// Pause input: request blur immediately, before the stock menu request.

@addField(CPlayerInput)
var m_pauseMenuBlurPending : bool;

@wrapMethod(CPlayerInput)
function OnIngameMenu(action : SInputAction)
{
	// Mirrors the stock request conditions. If another mod changes them and
	// no menu opens, the watchdog removes the blur again.
	if (!m_pauseMenuBlurPending
		&& IsReleased(action)
		&& theGame.GetMenuToOpen() != 'GlossaryTutorialsMenu'
		&& !theGame.GetGuiManager().IsAnyMenu()
		&& !theGame.IsBlackscreenOrFading()
		&& FactsQuerySum("nge_pause_menu_disabled") <= 0)
	{
		m_pauseMenuBlurPending = true;
		FullscreenBlurSetup(PauseMenuBlurIntensity());
		// Acknowledgement can be synchronous, so register cleanup first.
		if (thePlayer)
		{
			thePlayer.AddTimer('PauseMenuBlurRequestCheck', 0.25, true);
		}
	}
	wrappedMethod(action);
}

@wrapMethod(CPlayerInput)
function Destroy()
{
	PauseMenuBlurCancelRequest();
	wrappedMethod();
}

@addMethod(CPlayerInput)
function PauseMenuBlurMenuOpened()
{
	m_pauseMenuBlurPending = false;
	if (thePlayer)
	{
		thePlayer.RemoveTimer('PauseMenuBlurRequestCheck');
	}
}

@addMethod(CPlayerInput)
function PauseMenuBlurRequestCheck()
{
	if (!m_pauseMenuBlurPending)
	{
		if (thePlayer)
		{
			thePlayer.RemoveTimer('PauseMenuBlurRequestCheck');
		}
		return;
	}
	if (!theGame.GetGuiManager().IsAnyMenu())
	{
		PauseMenuBlurCancelRequest();
	}
}

@addMethod(CPlayerInput)
function PauseMenuBlurCancelRequest()
{
	if (m_pauseMenuBlurPending)
	{
		FullscreenBlurSetup(0.0);
	}
	m_pauseMenuBlurPending = false;
	if (thePlayer)
	{
		thePlayer.RemoveTimer('PauseMenuBlurRequestCheck');
	}
}

// ---------------------------------------------------------------------------
// Watchdog timer. CPlayerInput is not an entity, so the player owns it.

@addMethod(CR4Player)
timer function PauseMenuBlurRequestCheck(dt : float, id : int)
{
	var handler : CPlayerInput;

	if (this != thePlayer)
	{
		RemoveTimer('PauseMenuBlurRequestCheck');
		return;
	}
	handler = GetInputHandler();
	if (handler)
	{
		handler.PauseMenuBlurRequestCheck();
	}
}

// ---------------------------------------------------------------------------
// Pause container: owns blur and dimming for the full menu lifetime. This
// also covers menu-opening paths that bypass the input listener.

@addField(CR4CommonIngameMenu)
var m_pauseMenuBlurActive : bool;

@wrapMethod(CR4CommonIngameMenu)
function OnConfigUI()
{
	wrappedMethod();
	// The stock rejection path closes the menu without configuring it.
	if (m_configUICalled)
	{
		PauseMenuBlurStart();
	}
	else
	{
		PauseMenuBlurCancelRequest();
	}
}

@wrapMethod(CR4CommonIngameMenu)
function OnClosingMenu()
{
	PauseMenuBlurStop();
	wrappedMethod();
}

@addMethod(CR4CommonIngameMenu)
function PauseMenuBlurIsActive() : bool
{
	return m_pauseMenuBlurActive;
}

@addMethod(CR4CommonIngameMenu)
function PauseMenuBlurStart()
{
	var handler : CPlayerInput;

	if (!m_pauseMenuBlurActive)
	{
		FullscreenBlurSetup(PauseMenuBlurIntensity());
		m_pauseMenuBlurActive = true;
		BlurLayer(true);
	}
	if (thePlayer)
	{
		handler = thePlayer.GetInputHandler();
		if (handler)
		{
			handler.PauseMenuBlurMenuOpened();
		}
	}
}

@addMethod(CR4CommonIngameMenu)
function PauseMenuBlurStop()
{
	if (m_pauseMenuBlurActive)
	{
		m_pauseMenuBlurActive = false;
		BlurLayer(false);
		FullscreenBlurSetup(0.0);
	}
}

@addMethod(CR4CommonIngameMenu)
function PauseMenuBlurCancelRequest()
{
	var handler : CPlayerInput;

	if (thePlayer)
	{
		handler = thePlayer.GetInputHandler();
		if (handler)
		{
			handler.PauseMenuBlurCancelRequest();
		}
	}
}

// ---------------------------------------------------------------------------
// BlurLayer(true) adds the stock 75% black overlay. Popup cleanup calls
// m_parentMenu.BlurLayer(false); keep the dimming while still paused.

@wrapMethod(CR4MenuBase)
function BlurLayer(value : bool)
{
	var pauseMenu : CR4CommonIngameMenu;
	var keep : bool;

	keep = value;
	pauseMenu = (CR4CommonIngameMenu)this;
	if (pauseMenu && pauseMenu.PauseMenuBlurIsActive())
	{
		keep = true;
	}
	wrappedMethod(keep);
}
