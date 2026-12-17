// Part of the fullscreen_presenter library — see ../fullscreen_presenter.dart.
// Split out for navigability; all imports live in the main library file.
part of '../fullscreen_presenter.dart';

/// Zoom-toetsen voor een groot mermaid-diagram tijdens het presenteren (#930):
/// `-` uit, `=`/`+` in, met de numpad-varianten. Top-level (niet in de extensie)
/// zodat deze mapping niet meetelt in de toch al forse [_FullscreenPresenterState].
///
/// Geeft `null` bij een niet-zoom-toets, zodat de gewone afhandeling het overneemt.
/// Staat er geen zoombaar diagram op de dia, dan doet [MermaidViewController.zoomBy]
/// niets en laten we de toets doorvallen ([KeyEventResult.ignored]) — dezelfde
/// factoren als de knoppen rechtsonder op het diagram (1.25 / 0.8).
KeyEventResult? _handleZoomKey(
  _FullscreenPresenterState state,
  LogicalKeyboardKey key,
) {
  final double factor;
  if (key == LogicalKeyboardKey.minus ||
      key == LogicalKeyboardKey.numpadSubtract) {
    factor = 0.8;
  } else if (key == LogicalKeyboardKey.equal ||
      key == LogicalKeyboardKey.add ||
      key == LogicalKeyboardKey.numpadAdd) {
    factor = 1.25;
  } else {
    return null;
  }
  return state._mermaidView.zoomBy(factor)
      ? KeyEventResult.handled
      : KeyEventResult.ignored;
}

KeyEventResult? _handleTimedPresentationKey(
  _FullscreenPresenterState state,
  LogicalKeyboardKey key,
) {
  if (!state.widget.presentationTiming.enabled) return null;
  if (_digits.containsKey(key)) return KeyEventResult.handled;
  switch (key) {
    case LogicalKeyboardKey.space:
      state._timedSession.togglePause();
      return KeyEventResult.handled;
    case LogicalKeyboardKey.enter:
    case LogicalKeyboardKey.numpadEnter:
      if (state._timedSession.phase == _TimedSessionPhase.ready ||
          state._timedSession.phase == _TimedSessionPhase.finished) {
        state._timedSession.startCountdown();
      }
      return KeyEventResult.handled;
    case LogicalKeyboardKey.arrowRight:
    case LogicalKeyboardKey.arrowLeft:
    case LogicalKeyboardKey.pageDown:
    case LogicalKeyboardKey.pageUp:
    case LogicalKeyboardKey.home:
    case LogicalKeyboardKey.end:
    case LogicalKeyboardKey.keyA:
    case LogicalKeyboardKey.keyL:
    case LogicalKeyboardKey.keyM:
    case LogicalKeyboardKey.keyK:
    case LogicalKeyboardKey.keyR:
    case LogicalKeyboardKey.keyG:
      return KeyEventResult.handled;
    default:
      return null;
  }
}

extension _PresenterKeys on _FullscreenPresenterState {
  KeyEventResult _handleKey(FocusNode _, KeyEvent event) {
    if (!_keyboard.accepts(event)) return KeyEventResult.ignored;
    final hw = HardwareKeyboard.instance;
    return _handleLogicalKey(
      event.logicalKey,
      meta: hw.isMetaPressed,
      control: hw.isControlPressed,
      shift: hw.isShiftPressed,
    );
  }

  /// Dezelfde afhandeling, maar zonder [KeyEvent] — zodat het beamervenster
  /// zijn toetsen hierheen kan doorsturen. Dat is een eigen venster met een
  /// eigen engine, dus zijn [HardwareKeyboard] staat volledig los van deze:
  /// de modifiers reizen daarom mee in plaats van dat we ze hier uitlezen.
  KeyEventResult _handleLogicalKey(
    LogicalKeyboardKey key, {
    bool meta = false,
    bool control = false,
    bool shift = false,
  }) {
    if (_searchSession.isOpen) return KeyEventResult.handled;
    if ((meta || control) && key == LogicalKeyboardKey.keyF) {
      unawaited(_searchSession.open(this));
      return KeyEventResult.handled;
    }

    // Cmd+W / Ctrl+W sluit de presentatie, net als het sluiten van een venster
    // elders in het systeem — werkt in elke modus, ongeacht overlays.
    if ((meta || control) && key == LogicalKeyboardKey.keyW) {
      _exit();
      return KeyEventResult.handled;
    }

    // Sneltoets-overzicht vangt alles: sluiten met ? / H / Esc.
    if (_helpOpen) {
      if (key == LogicalKeyboardKey.escape ||
          key == LogicalKeyboardKey.keyH ||
          key == LogicalKeyboardKey.question) {
        _rebuild(() => _helpOpen = false);
      }
      return KeyEventResult.handled;
    }

    // Doeltijd-invoer vangt cijfers/Enter/Esc tot de invoer klaar is.
    if (_targetInput) return _handleTargetKey(key);

    // Gebruikersnotities: sluiten/togglen en bladeren met PgUp/PgDn; overige
    // toetsen (inclusief pijltjes, die de cursor besturen) naar het veld.
    if (_userNotesMode) {
      if (key == LogicalKeyboardKey.escape) {
        _closeUserNotesMode();
        return KeyEventResult.handled;
      }
      if ((control || meta) && key == LogicalKeyboardKey.keyN) {
        _toggleUserNotesMode();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.pageDown) {
        _next(allowInUserNotes: true);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.pageUp) {
        _prev(allowInUserNotes: true);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    // Een getypt antwoord vangt de toetsen: ze horen in het invoerveld en niet
    // bij de sneltoetsen. Enter bevestigt en PgUp/PgDn blijven werken, zodat
    // een presentatieklikker niet stilvalt.
    if (_answerInput) {
      if (key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter) {
        _onAnswerSubmit();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.pageDown) {
        _next();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.pageUp) {
        _prev();
        return KeyEventResult.handled;
      }
      // Esc valt bewust dóór naar de gewone afhandeling: die sluit de
      // presentatie, en dat moet ook kunnen terwijl er een vraag open staat.
      if (key != LogicalKeyboardKey.escape) return KeyEventResult.ignored;
    }

    // Terwijl het raster open is, sturen de pijltjes een aparte cursor aan.
    if (_gridOpen) return _handleGridKey(key);

    // Tabelbewerking: navigatie-toetsen voor celkeuze; tekstinvoer blijft intact.
    if (_tableEditMode) return _handleTableEditKey(key);

    final timedResult = _handleTimedPresentationKey(this, key);
    if (timedResult != null) return timedResult;

    // Cijfers verzamelen om naar een slidenummer te springen.
    final digit = _digits[key];
    if (digit != null) {
      _appendDigit(digit);
      return KeyEventResult.handled;
    }

    if ((control || meta) && key == LogicalKeyboardKey.keyN) {
      _toggleUserNotesMode();
      return KeyEventResult.handled;
    }

    return _handleNavKey(key, shift: shift);
  }

  KeyEventResult _handleNavKey(LogicalKeyboardKey key, {bool shift = false}) {
    final last = widget.slides.length - 1;
    final zoom = _handleZoomKey(this, key);
    if (zoom != null) return zoom;
    switch (key) {
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
        // Met een getypt nummer: springen; anders gewoon door.
        if (_typed.isNotEmpty) {
          _commitTyped();
        } else {
          _next();
        }
        return KeyEventResult.handled;
      case LogicalKeyboardKey.backspace:
        if (_typed.isNotEmpty) {
          _rebuild(() => _typed = _typed.substring(0, _typed.length - 1));
        }
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyH:
      case LogicalKeyboardKey.question:
        _toggleHelp();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowRight:
      case LogicalKeyboardKey.space:
      case LogicalKeyboardKey.pageDown:
        _next();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowLeft:
      case LogicalKeyboardKey.pageUp:
        _prev();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.home:
        _goTo(0);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.end:
        _goTo(last);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyP:
        _togglePresenterView();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyF:
        // Fix het kwaliteitsprobleem op de getoonde dia ter plekke (#914),
        // zonder de presentatie te onderbreken.
        _fixCurrentSlide();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyN:
        // Kale N opent de eigen notities, net als elke andere letter hier een
        // kale sneltoets is. Ctrl/Cmd+N blijft óók werken: binnen het
        // notitieveld typt een kale N gewoon een 'n', dus dáár is de
        // modifier-variant de enige die kan sluiten (zie [_handleKey]).
        _toggleUserNotesMode();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyR:
        _resetTimer();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyK:
        _beginTargetInput();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyB:
        _toggleBlank(_Blank.black);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyW:
        _toggleBlank(_Blank.white);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyG:
        _toggleGrid();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyA:
        _toggleAutoPlay();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyL:
        _toggleLoop();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyM:
        _toggleMediaAdvance();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyV:
        // Desktop-only (#2158): op web staat de knop er ook niet.
        if (!isDesktopNative) return KeyEventResult.ignored;
        _toggleMicMonitor(this);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyS:
        _cycleDisplay();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyD:
        _setTool(InkTool.pen);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyT:
        _setTool(InkTool.highlighter);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyE:
        if (shift) {
          _setTool(InkTool.eraser);
        } else if (_currentSlideTableEditable) {
          _toggleTableEditMode();
        } else {
          _setTool(InkTool.eraser);
        }
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyX:
        _setTool(InkTool.laser);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyC:
        _clearCurrentInk();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.escape:
        // Gelaagd: gebruikersnotities, tabelbewerking, gereedschap, getypt
        // nummer, blanco, afsluiten.
        if (_userNotesMode) {
          _closeUserNotesMode();
        } else if (_tableEditMode) {
          _exitTableEditMode();
        } else if (_tool != null) {
          _rebuild(() => _tool = null);
          _onLaserMove(null);
        } else if (_typed.isNotEmpty) {
          _clearTyped();
        } else if (_blank != _Blank.none) {
          _rebuild(() => _blank = _Blank.none);
        } else {
          _exit();
        }
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  /// Toetsen terwijl de doeltijd wordt ingevoerd (MMSS). Alles wordt
  /// opgeslokt zodat losse cijfers niet als slidesprong gelden.
  KeyEventResult _handleTargetKey(LogicalKeyboardKey key) {
    final digit = _digits[key];
    if (digit != null) {
      _rebuild(() {
        _targetTyped += digit;
        if (_targetTyped.length > 4) {
          _targetTyped = _targetTyped.substring(_targetTyped.length - 4);
        }
      });
      return KeyEventResult.handled;
    }
    switch (key) {
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
      case LogicalKeyboardKey.keyK:
        _commitTarget();
      case LogicalKeyboardKey.backspace:
        if (_targetTyped.isNotEmpty) {
          _rebuild(
            () => _targetTyped = _targetTyped.substring(
              0,
              _targetTyped.length - 1,
            ),
          );
        }
      case LogicalKeyboardKey.escape:
        _cancelTargetInput();
      default:
        break;
    }
    return KeyEventResult.handled;
  }

  /// Toetsen terwijl het rasteroverzicht open is.
  KeyEventResult _handleGridKey(LogicalKeyboardKey key) {
    final last = widget.slides.length - 1;
    switch (key) {
      case LogicalKeyboardKey.arrowRight:
        _moveGridCursor(1);
      case LogicalKeyboardKey.arrowLeft:
        _moveGridCursor(-1);
      case LogicalKeyboardKey.arrowDown:
        _moveGridCursor(_gridCols);
      case LogicalKeyboardKey.arrowUp:
        _moveGridCursor(-_gridCols);
      case LogicalKeyboardKey.home:
        _setGridCursor(0);
      case LogicalKeyboardKey.end:
        _setGridCursor(last);
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
      case LogicalKeyboardKey.space:
        _jumpTo(_gridCursor);
      case LogicalKeyboardKey.keyG:
      case LogicalKeyboardKey.escape:
        _rebuild(() => _gridOpen = false);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }
}
