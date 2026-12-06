<script setup>
  import { createAgoraVoiceSession, createHttpVoiceBackend } from '../../lib/agora-aiui/voice.js';
  import { getCallCopy } from './copy.js';
  import { createCallTools } from './tools.js';
  import wx from 'wx';
  import { captureInkPhoto, capturePhoto } from './photo.js';
  import configuration from '../../configuration.js';
  import { changedFields, createCaptionReader, presentCall, readingFromCaption } from './presentation.js';

  const copy = getCallCopy(configuration.provider);

  // Give the mounted camera a short warm-up before asking the native context for one still.
  function waitForCamera(signal) {
    return new Promise((resolve) => {
      const cancel = () => {
        clearTimeout(timer);
        resolve(false);
      };
      const timer = setTimeout(() => {
        signal.removeEventListener('abort', cancel);
        resolve(true);
      }, 700);
      signal.addEventListener('abort', cancel, { once: true });
    });
  }

  export default {
    data: {
      ...presentCall({}, false, {}, configuration.provider),
      copy,
      photoFirstTrial: configuration.photoFirstTrial === true,
      inkCamera: configuration.cameraCapture === 'ink-camera' && !configuration.photoFirstTrial,
      cameraOpen: false,
      closing: false,
      trialStartLabel: 'Take photo & talk',
      micMuted: false,
      micSuppressed: false,
      speakerMuted: false,
      clock: '00:00',
      orbColor: 'default',
      pressed: '',
      captionSpeaker: '',
      captionLines: [],
      readingCaptions: false,
      controlFocus: 'photo',
      voiceFocus: 'end',
      captionPage: 0,
      captionTotal: 0,
      captionFollowing: true,
      reviewAfterCall: false,
      captionStatus: '',
      photoReady: false,
      photoBusy: false,
      photoStatus: '',
      reading: null,
      lastAi: '',
      hud: 'seek',
      hudView: 'idle',
      ringSrc: '/assets/m/arc-00.svg', iconSrc: '', mRing: 0, mTick: 1, mTopY: 0, mBotY: 0, mLeftX: 0, mRightX: 0, mDot: 1, mIcon: 0,
      mChoice: 0, mChoiceX: 0, mChoiceXN: 0, mMic: 0, mMicRing: 0, mRead: 0, mReadY: -120,
      line1: '',
      row0: '', row1: '', row2: '', row3: '', row4: '',
      mY0: 0, mY1: 0, mY2: 0, mY3: 0, mY4: 0, mS0: 0, mS1: 0, mS2: 0, mS3: 0, mS4: 0,
      line2: '',
      micFocus: 0,
      shownValue: '',
    },
    onLoad() {
      this.unloaded = false;
      this.readWindowInfo();
      this.nextStartAt = 0;
      this.nextControlAt = 0;
      this.readerClock = setInterval(() => {
        if (this.unloaded || this.pageHidden) return;
        const now = Date.now();
        if (this.photoNoticeUntil && now >= this.photoNoticeUntil) {
          this.photoNoticeUntil = 0;
          if (!this.data.photoBusy) this.setData({ photoStatus: '' });
        }
        if ((this.data.canControl || this.data.reviewAfterCall) && !this.data.cameraOpen && this.reader) this.renderCaptions(now);
        const r = this.data.reading;
        const shown = r && now < (this.showUntil || 0);
        const hud = this.data.photoBusy ? 'lock' : r?.state === 'ask' ? 'over' : !shown ? 'seek' : r.state === 'flagged' ? 'flag' : r.state === 'fixed' ? 'fix' : 'ok';
        // The template binds plain strings only: nested ternaries and string joins in bindings left the device
        // lens on the idle reticle during live readings (2026-12-06), so the class and readout are computed here.
        const d = this.data;
        const hudView = d.closing ? 'idle' : d.active ? hud : d.phase === 'failed' ? 'failed' : 'idle';
        const note = now < (this.noteUntil || 0) ? this.note : null;
        const line1 = note ? note[0] : r ? r.gauge : '';
        const line2 = note ? note[1] : r ? (d.shownValue || r.value) + (r.state === 'ask' && r.limit ? ` / ${r.limit}` : '') : '';
        // Ink does not restyle children on a parent class change and ink:if has no start state, so every lens
        // element stays mounted and lensFrame() drives it from JS (device probe, 2026-12-06 14:43).
        this.lensView = this.menuOpen && d.active ? 'menu' : note && d.active ? 'note'
          : hudView === 'seek' && now < (this.closerUntil || 0) ? 'closer' : hudView;
        this.startLens();
        if (hudView !== d.hudView || line1 !== d.line1 || line2 !== d.line2) this.setData({ hudView, line1, line2 });
        if (hud !== this.data.hud) {
          this.setData({ hud });
          this.earcon(hud);
          this.overAgainAt = hud === 'over' ? now + 3000 : 0;
        }
        // Over limit with no answer: one more low pulse after 3 s.
        if (this.overAgainAt && now >= this.overAgainAt) {
          this.overAgainAt = 0;
          if (this.data.hud === 'over') this.earcon('over');
        }
        // The call starts itself on page open; if it fails or the server drops it, retry at 2, 4, then 8 s.
        if (this.data.active) this.retryAt = 0;
        else if (!this.userEnded && this.data.orbAction === 'start' && (this.data.phase === 'failed' || this.data.phase === 'stopped')) {
          if (!this.retryAt) { this.retryDelay = 2000; this.retryAt = now + 2000; }
          else if (now >= this.retryAt) {
            this.retryDelay = Math.min(this.retryDelay * 2, 8000);
            this.retryAt = now + this.retryDelay;
            this.earcon('error');
            this.activateOrb();
          }
        }
        // The next photo waits until the previous one is acked or rejected, then 3 s more.
        if (this.data.photoBusy || this.photoController) this.nextAutoPhotoAt = Math.max(this.nextAutoPhotoAt || 0, now + 6000);
        // Proactive reading: every 8 s take a frame by itself. Pause while the agent talks or waits for yes or no.
        if (this.data.canControl && this.data.photoReady && !this.data.photoBusy && !this.photoController &&
          this.data.phase === 'listening' && this.data.reading?.state !== 'ask' && now >= (this.nextAutoPhotoAt || 0)) {
          this.nextAutoPhotoAt = now + 6000;
          void this.takePhoto();
        }
      }, 100);
      this.backend = createHttpVoiceBackend({
        baseURL: configuration.backendURL,
        allowPrivateHttp: true,
        authorization: configuration.authorization,
      });
    },
    onKeyUp(event) {
      if (this.unloaded || this.pageHidden) return;
      if (this.data.closing) {
        if (event.code !== 'Backspace' || this.closeThroughWindow) event.preventDefault();
        return;
      }
      // Function panel (user brief 2026-12-06): one tap opens a centred list, swipe scrolls it, tap picks, Back closes.
      if (this.menuOpen && ['Backspace', 'ArrowUp', 'ArrowDown', 'Enter'].includes(event.code)) {
        event.preventDefault();
        if (event.code === 'Backspace') this.closeMenu();
        else if (event.code === 'Enter') this.tapLens();
        else this.moveMenu(event.code === 'ArrowUp' ? -1 : 1);
        return;
      }
      // Rokid touchpad tap arrives as Enter, the temple button as GlobalHook (aiui_ref page-events.en-US.md 232-314).
      // During a live round both open the function panel; photos are taken automatically, so neither is needed for capture.
      if ((event.code === 'Enter' || event.code === 'GlobalHook') && this.data.active && !this.data.readingCaptions &&
          !this.data.reviewAfterCall && !this.data.cameraOpen) {
        event.preventDefault();
        this.tapLens();
        return;
      }
      if (event.code === 'Backspace') {
        // At the root Ink closes on an unhandled Back. Keep the JS context alive
        // while an active call releases its microphone, WHIP and cloud session.
        if (this.data.active || this.photoController || this.data.photoBusy) {
          this.closeThroughWindow = typeof window !== 'undefined' && typeof window.close === 'function';
          if (this.closeThroughWindow) event.preventDefault();
          this.setData({ closing: true });
          this.releaseForExit().then(() => {
            if (this.closeThroughWindow && !this.unloaded) window.close();
          });
        }
        return;
      }
      if ((event.code === 'ArrowUp' || event.code === 'ArrowDown') && this.reader && !this.data.cameraOpen &&
          ((this.data.canControl && this.data.photoReady) || this.data.reviewAfterCall)) {
        event.preventDefault();
        if (this.data.photoBusy) return;
        if (this.data.readingCaptions) {
          const now = Date.now();
          this.reader.move(event.code === 'ArrowUp' ? -1 : 1, now);
          this.renderCaptions(now);
        } else {
          const controls = this.data.reviewAfterCall ? ['start', 'captions'] : ['photo', 'captions', 'end'];
          const delta = event.code === 'ArrowUp' ? -1 : 1;
          const index = controls.indexOf(this.data.controlFocus);
          this.setData({ controlFocus: controls[(index + delta + controls.length) % controls.length] });
        }
        return;
      }
      if (this.data.active && !this.data.reviewAfterCall && !(this.data.canControl && this.data.photoReady)) {
        if ((event.code === 'ArrowUp' || event.code === 'ArrowDown') && this.data.canControl) {
          event.preventDefault();
          const controls = this.voiceControls();
          const delta = event.code === 'ArrowUp' ? -1 : 1;
          const index = controls.indexOf(this.data.voiceFocus);
          this.setData({ voiceFocus: controls[(index + delta + controls.length) % controls.length] });
          return;
        }
        if (event.code === 'Enter') {
          event.preventDefault();
          this.activateVoiceControl(this.data.voiceFocus);
          return;
        }
      }
      // GlobalHook also occurs for gestures other than confirmation.
      if (!this.data.inkCamera && !this.data.photoFirstTrial && event.code === 'GlobalHook' && ['idle', 'failed'].includes(this.data.phase)) {
        void this.connect();
        return;
      }
      if (event.code !== 'Enter') return;
      if (this.data.readingCaptions || this.data.reviewAfterCall || (this.data.canControl && this.data.photoReady)) {
        event.preventDefault();
        this.activateSelection();
      } else if (!this.data.active && !this.data.busy) {
        event.preventDefault();
        void this.connect();
      }
    },
    activateSelection(requested) {
      if (this.unloaded || this.pageHidden || this.data.closing || this.data.cameraOpen || this.data.photoBusy || this.data.busy) return;
      if (Date.now() < this.nextControlAt || Date.now() < this.nextStartAt) return;
      if (this.data.readingCaptions) {
        this.leaveReading();
        return;
      }
      if (!this.data.reviewAfterCall && !(this.data.canControl && this.data.photoReady)) return;
      const control = typeof requested === 'string' ? requested : this.data.controlFocus;
      if (control === 'captions' && this.reader) {
        const now = Date.now();
        this.nextControlAt = now + 350;
        this.reader.hold(now);
        this.setData({ readingCaptions: true, controlFocus: 'captions' });
        this.renderCaptions(now);
      } else if (control === 'start' && !this.data.active) {
        void this.connect();
      } else if (control === 'end' && this.data.active) {
        this.nextControlAt = Date.now() + 350;
        this.stop();
      } else if (control === 'photo' && this.data.canControl) {
        if (this.data.controlFocus !== 'photo') this.setData({ controlFocus: 'photo' });
        this.activatePhotoControl();
      }
    },
    voiceControls() {
      if (!this.data.canControl) return ['end'];
      return this.data.micSuppressed ? ['end', 'sound'] : ['microphone', 'end', 'sound'];
    },
    activateVoiceControl(control) {
      const now = Date.now();
      if (this.unloaded || this.pageHidden || this.data.closing || !this.data.active || this.data.phase === 'stopping' ||
          now < this.nextStartAt || now < this.nextControlAt || !this.voiceControls().includes(control)) return;
      this.nextControlAt = now + 350;
      this.setData({ voiceFocus: control });
      if (control === 'end') this.stop();
      else if (control === 'microphone') this.toggleMicrophone();
      else if (this.data.canResume) void this.resumeAudio();
      else this.toggleSpeaker();
    },
    selectVoiceEnd() { this.activateVoiceControl('end'); },
    selectVoiceMic() { this.activateVoiceControl('microphone'); },
    selectVoiceSound() { this.activateVoiceControl('sound'); },
    selectEnd() { this.activateSelection('end'); },
    selectPhoto() { this.activateSelection('photo'); },
    selectCaptions() { this.activateSelection('captions'); },
    selectStart() { this.activateSelection('start'); },
    leaveReading() {
      const now = Date.now();
      this.nextControlAt = now + 350;
      if (this.data.canControl) this.reader.jumpToLatest(now);
      this.setData({ readingCaptions: false, controlFocus: 'captions' });
      this.renderCaptions(now);
    },
    activatePhotoControl() {
      if (this.unloaded || this.pageHidden || this.data.closing || !this.data.canControl || !this.data.photoReady) return;
      const now = Date.now();
      if (now < this.nextControlAt || now < this.nextStartAt || this.data.photoBusy) return;
      // A host can deliver both the confirmation key and a completed tap.
      this.nextControlAt = now + 450;
      if (this.data.canResume) void this.resumeAudio();
      else if (this.data.speakerMuted) this.toggleSpeaker();
      else void this.takePhoto();
    },
    closeViewfinder() {
      if (!this.unloaded && this.data.cameraOpen) this.setData({ cameraOpen: false });
    },
    readWindowInfo() {
      if (typeof window !== 'undefined' && window.innerWidth > 0 && window.innerHeight > 0) return;
      try {
        if (typeof wx !== 'undefined') this.windowInfo = wx.getWindowInfo?.();
      } catch {
        // Some hosts expose neither window size API.
      }
    },
    onReady() {
      // Start the call without waiting for a tap.
      this.autoStart = setTimeout(() => {
        if (!this.unloaded && !this.data.active && this.data.orbAction === 'start') this.activateOrb();
      }, 500);
    },
    // During a round a tap opens the function panel, a second tap picks the centred row.
    // Ink can deliver one temple tap both as Enter and as a bindtap, so taps within 350 ms count once.
    tapLens() {
      if (this.data.closing || this.unloaded) return;
      const now = Date.now();
      if (now < (this.nextTapAt || 0)) return;
      this.nextTapAt = now + 350;
      if (!this.data.active) { this.userEnded = false; this.activateOrb(); return; }
      if (!this.menuOpen) { this.menuOpen = true; this.menuSel = 0; this.menuItems(); return; }
      const pick = this.menuItems()[this.menuSel].id;
      this.closeMenu();
      const all = Object.values(this.round || {});
      const flagged = all.filter((x) => x.state === 'flagged');
      const show = (a, b) => { this.note = [a, b]; this.noteUntil = now + 4000; };
      if (pick === 'end') { this.userEnded = true; this.stop(); }
      else if (pick === 'report') show(`${all.length} read`, `${flagged.length} flagged`);
      else if (pick === 'flags') show('Flags', flagged.length ? flagged.map((x) => x.gauge).join(', ') : 'none');
      else if (pick === 'limit') {
        const limits = all.filter((x) => x.limit).map((x) => `${x.gauge} ${x.limit}`);
        show('Limit', limits.length ? limits.join(', ') : 'say a new limit');
      }
    },
    menuItems() {
      const all = Object.values(this.round || {});
      const items = [
        { id: 'report', label: `Report ${all.length}` },
        { id: 'flags', label: `Flags ${all.filter((x) => x.state === 'flagged').length}` },
        { id: 'limit', label: 'Limit' },
        { id: 'end', label: 'End round' },
        { id: 'close', label: 'Close' },
      ];
      const rows = {};
      items.forEach((it, k) => { rows[`row${k}`] = it.label; });
      if (items.some((it, k) => this.data[`row${k}`] !== it.label)) this.setData(rows);
      return items;
    },
    moveMenu(delta) {
      this.menuSel = Math.max(0, Math.min(4, (this.menuSel || 0) + delta));
    },
    closeMenu() { this.menuOpen = false; },
    // Every lens state also has a short sound, so the wearer never has to look (docs/sounds.md).
    earcon(state) {
      const file = { lock: 'lock', ok: 'in-range', over: 'over', flag: 'done', fix: 'pencil', failed: 'error', error: 'error' }[state];
      if (!file || this.unloaded) return;
      try {
        this.sounds ??= {};
        this.sounds[file] ??= new Sound(`/assets/sounds/${file}.wav`);
        this.sounds[file].play();
      } catch {
        // A missing sound file must never break the lens.
      }
    },
    onShow() {
      this.readWindowInfo();
      this.pageHidden = false;
      this.resumePhoto?.();
    },
    onHide() {
      // The native viewfinder or permission dialog can temporarily cover this page.
      this.pageHidden = true;
      if (this.data.inkCamera && (this.data.cameraOpen || this.photoController)) this.cancelPhoto();
    },
    // Lens timeline (Figma Rounds v4 1 to 7, user brief 2026-12-06): reticle; on lock the ticks fold in and a ring
    // fills from 12 o'clock; on a result the ring closes, a check draws inside it (Face ID style), then the
    // ring folds back into the reticle while the reading slides down from the centre to its Figma place.
    startLens() {
      if (this.lensTimer) return;
      const L = (this.lens = { view: 'idle', at: Date.now(), arc: 0, chk: 0, ring: 0, tick: 1, inw: 0, dot: 1, icon: 0,
        choice: 0, mic: 0, mring: 0, read: 0, edge: 0, menu: 0, pos: 0 });
      const ease = (t) => (t <= 0 ? 0 : t >= 1 ? 1 : t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2);
      const to = (k, v, rate = 0.22) => { L[k] += (v - L[k]) * rate; if (Math.abs(v - L[k]) < 0.002) L[k] = v; };
      this.lensTimer = setInterval(() => {
        const now = Date.now();
        const v = this.lensView || 'idle';
        if (v !== L.view) { L.prev = L.view; L.view = v; L.at = now; }
        const t = now - L.at;
        const result = ['ok', 'over', 'flag', 'fix', 'failed'].includes(v);
        let icon = '';
        if (v === 'menu' || v === 'note') {
          to('tick', 0, 0.3); to('dot', 0, 0.3); to('ring', 0, 0.3); to('icon', 0, 0.3); to('choice', 0, 0.3);
          to('mic', 0, 0.3); to('read', v === 'note' ? 1 : 0, 0.25); L.chk = 0;
        } else if (v === 'lock') {
          to('tick', 0, 0.3); to('inw', 6, 0.3); to('dot', 2, 0.25); to('ring', 1, 0.3); to('mic', 0, 0.3); to('read', 0, 0.3);
          L.chk = 0;
          L.arc += (0.85 - L.arc) * 0.035; // fills toward 85% while the photo is being read
        } else if (result) {
          L.arc = Math.min(1, L.arc + 0.12); // close the ring
          const drawT = t - 150;
          if (v === 'ok') {
            L.chk = ease(drawT / 350);
            const back = ease((t - 1100) / 400); // after the check holds, fold back into the reticle
            L.ring = 1 - back; L.tick = back; L.inw = 6 * (1 - back); L.dot = back;
          } else {
            icon = v === 'flag' ? 'flag' : v === 'fix' ? 'pencil' : 'warn';
            L.chk = 0; to('ring', 1); to('tick', 0, 0.3); to('dot', 0, 0.3);
            L.icon = ease(drawT / 300);
          }
          to('choice', v === 'over' ? ease((t - 300) / 300) : 0, 0.35);
          L.read = v === 'failed' ? 0 : ease((t - (v === 'ok' ? 1100 : 300)) / 400);
          to('mic', 0, 0.3);
        } else if (v === 'closer') {
          // Come-closer cue (Figma 13, user brief 2026-12-06): the reticle ticks start at the screen edges and
          // gather into the centre in 700 ms, hold 300 ms, repeat. No box asset.
          const cycle = (t % 1000) / 700;
          L.edge = 1 - ease(cycle);
          to('tick', 1, 0.25); to('dot', 1, 0.25); to('ring', 0, 0.25); to('mic', 0, 0.3); to('read', 0, 0.2);
        } else {
          to('tick', 1, 0.25); to('inw', 0, 0.25); to('dot', 1, 0.25); to('ring', 0, 0.25); to('icon', 0, 0.3);
          to('choice', 0, 0.3); to('read', 0, 0.2); L.chk = 0;
          if (L.ring === 0) L.arc = 0;
          to('mic', v === 'seek' ? 1 : 0, 0.25);
        }
        if (v !== 'closer') L.edge = 0;
        // Panel rows scroll like a drum: the picked row sits at the centre at full size, neighbours shrink
        // and slide 56 px away; rows two or more steps off fold to 0.
        to('menu', v === 'menu' ? 1 : 0, 0.3);
        L.pos = (L.pos ?? 0) + ((this.menuSel || 0) - (L.pos ?? 0)) * 0.25;
        const focus = (this.data.micFocus || 0) / 5;
        to('mring', L.mic * (1 - focus * 0.333), 0.35); // 66 px quiet, 44 px loud (Figma 7)
        const ringSrc = L.chk > 0 ? `/assets/m/check-${String(Math.round(L.chk * 12)).padStart(2, '0')}.svg`
          : `/assets/m/arc-${String(Math.round(L.arc * 24)).padStart(2, '0')}.svg`;
        const iconSrc = icon ? `/assets/icon-${icon}.svg` : L.icon > 0.01 ? this.data.iconSrc : '';
        const f = (x) => Math.round(x * 1000) / 1000;
        const next = {
          ringSrc, iconSrc, mRing: f(L.ring), mTick: f(L.tick), mDot: f(L.dot),
          mIcon: f(L.icon), mChoice: f(L.choice), mChoiceX: f(100 * L.choice), mChoiceXN: f(-100 * L.choice),
          ...Object.fromEntries([0, 1, 2, 3, 4].flatMap((k) => {
            const dd = k - L.pos;
            return [[`mY${k}`, f(dd * 56)], [`mS${k}`, f(Math.abs(dd) > 1.2 ? 0 : L.menu * (1 - Math.abs(dd) * 0.45))]];
          })),
          mMic: f(L.mic), mMicRing: f(L.mring), mTopY: f(L.inw - 150 * L.edge), mBotY: f(-L.inw + 150 * L.edge),
          mLeftX: f(L.inw - 210 * L.edge), mRightX: f(-L.inw + 210 * L.edge), mRead: f(0.5 + 0.5 * L.read), mReadY: f(-120 * (1 - L.read)),
        };
        if (L.read < 0.01) next.mRead = 0;
        const d = this.data;
        if (Object.keys(next).some((k) => next[k] !== d[k])) this.setData(next);
      }, 33);
    },
    onUnload() {
      clearInterval(this.lensTimer);
      if (this.autoStart != null) clearTimeout(this.autoStart);
      for (const sound of Object.values(this.sounds ?? {})) sound.destroy?.();
      clearInterval(this.rollTimer);
      this.unloaded = true;
      void this.releaseForExit();
    },
    releaseForExit() {
      if (this.readerClock != null) clearInterval(this.readerClock);
      this.readerClock = null;
      this.reader = null;
      this.clearLevelTimer();
      if (this.pressTimer != null) clearTimeout(this.pressTimer);
      this.pressTimer = null;
      this.detachVoice();
      return this.stopVoice();
    },
    stopVoice() {
      if (!this.voice) return Promise.resolve();
      if (this.stoppingVoice !== this.voice) {
        this.stoppingVoice = this.voice;
        this.voiceCleanup = (async () => {
          try { await this.voice.stop(); } catch { /* The host must still be able to close. */ }
        })();
      }
      return this.voiceCleanup;
    },
    detachVoice() {
      if (this.voice && this.update) this.voice.removeEventListener('statechange', this.update);
    },
    clearLevelTimer(keepPhoto = false) {
      if (!keepPhoto) this.cancelPhoto();
      this.photoSessionId = null;
      if (this.levelTimer != null) clearInterval(this.levelTimer);
      this.levelTimer = null;
      this.captionController?.abort();
      this.captionController = null;
      if (this.captionTimer != null) clearInterval(this.captionTimer);
      if (this.captionRetry != null) clearTimeout(this.captionRetry);
      this.captionTimer = this.captionRetry = null;
    },
    photoNotice(message) {
      this.photoNoticeUntil = Date.now() + 4500;
      this.setData({ photoStatus: message });
    },
    cancelPhoto() {
      this.closeViewfinder();
      this.preCallImage = null;
      this.photoController?.abort();
      this.resumePhoto?.();
      this.resumePhoto = null;
      this.photoController = null;
      if (this.photoTimer != null) clearTimeout(this.photoTimer);
      this.photoTimer = null;
      if (!this.unloaded && this.data.photoBusy) this.setData({ photoBusy: false, photoStatus: '' });
    },
    async takePhoto(beforeCall = false) {
      if (this.unloaded || this.pageHidden || this.data.closing || this.photoController) return;
      if (beforeCall ? (!this.data.photoFirstTrial || this.data.active) : (!this.data.canControl || !this.photoSessionId)) return;
      let sessionId = this.photoSessionId;
      const useInk = this.data.inkCamera && !beforeCall;
      const controller = new AbortController();
      this.photoController = controller;
      const signal = controller.signal;
      this.press('photo');
      this.photoNoticeUntil = 0;
      this.setData({ photoBusy: true, cameraOpen: useInk, photoStatus: 'Taking photo…' });
      this.photoTimer = setTimeout(() => {
        if (this.photoController !== controller) return;
        this.cancelPhoto();
        if (beforeCall && this.voice?.getState().lifecycle === 'starting') void this.stopVoice();
        this.photoNotice('Photo timed out. Try again.');
      }, 45000);
      let sending = false;
      try {
        if (useInk) {
          if (!await waitForCamera(signal) || signal.aborted) return;
          if (this.unloaded || this.pageHidden || !this.data.canControl || this.photoSessionId !== sessionId) {
            this.photoNotice('Photo cancelled.');
            return;
          }
        }
        let image = useInk ? await captureInkPhoto(wx, signal) : await capturePhoto(signal);
        if (signal.aborted) return;
        if (useInk) {
          if (this.pageHidden || !this.data.canControl || this.photoSessionId !== sessionId) {
            this.photoNotice('Photo cancelled.');
            return;
          }
          this.closeViewfinder();
        }
        if (beforeCall) {
          // capturePhoto has released its video track. Only now may the voice session acquire audio.
          this.preCallImage = image;
          image = null;
          if (this.pageHidden) {
            await new Promise((resolve) => { this.resumePhoto = resolve; });
            if (signal.aborted) return;
            this.resumePhoto = null;
          }
          await this.startVoice(controller);
          if (signal.aborted) return;
          sessionId = this.photoSessionId;
          if (!sessionId) {
            this.photoNotice('Could not start a photo-enabled call.');
            return;
          }
          image = this.preCallImage;
          this.preCallImage = null;
        }
        sending = true;
        this.setData({ photoStatus: 'Sending photo…' });
        await this.backend.sendPhoto({
          sessionId, image, signal,
          ...(useInk ? { capturePhase: 'ink-camera' } : this.data.photoFirstTrial ? { capturePhase: beforeCall ? 'before-call' : 'during-call' } : {}),
        });
        if (!signal.aborted) this.photoNotice('Photo received. Ask your question.');
      } catch (error) {
        if (signal.aborted) return;
        let message = sending ? 'Could not send photo. Try again.' : 'Could not take photo. Try again.';
        if (useInk && error?.code === 'PHOTO_DARK') message = 'Photo is too dark. Try again.';
        else if (error?.name === 'NotAllowedError' || error?.name === 'SecurityError')
          message = 'Allow camera access and try again.';
        else if (!sending && error?.name === 'AbortError')
          message = 'Photo cancelled.';
        else if (!sending && ['Photo too large. Try again.', 'Unsupported photo format.', 'Camera unavailable on this device.', 'Rokid camera unavailable.'].includes(error?.message))
          message = error.message;
        this.photoNotice(message);
      } finally {
        if (this.photoController === controller) {
          if (useInk) this.closeViewfinder();
          this.preCallImage = null;
          clearTimeout(this.photoTimer);
          this.photoTimer = null;
          this.photoController = null;
          // Ignore the gesture that dismissed the system viewfinder.
          this.nextControlAt = Date.now() + 450;
          this.setData({ photoBusy: false });
        }
      }
    },
    // Rolls the reading number up from 0 to its value in 500ms, easing out. Only the text changes, so it works on the lens runtime.
    rollValue(value) {
      clearInterval(this.rollTimer);
      const m = /^(\d+(?:\.(\d+))?)(.*)$/.exec(value ?? '');
      if (!m) return this.setData({ shownValue: '' });
      const target = Number(m[1]);
      const digits = m[2]?.length ?? 0;
      const started = Date.now();
      this.rollTimer = setInterval(() => {
        const t = Math.min(1, (Date.now() - started) / 500);
        const eased = 1 - (1 - t) ** 3;
        this.setData({ shownValue: `${(target * eased).toFixed(digits)}${m[3]}` });
        if (t >= 1) clearInterval(this.rollTimer);
      }, 40);
    },
    showCaptions(messages, source) {
      if (!this.reader || !messages.length) return;
      this.reader.ingest(messages, source);
      const said = messages.filter((m) => m.role === 'assistant').at(-1);
      const reading = said && readingFromCaption(said.text, this.data.reading);
      if (reading && JSON.stringify(reading) !== JSON.stringify(this.data.reading)) {
        const rolled = reading.value !== this.data.reading?.value;
        this.setData({ reading });
        (this.round ??= {})[reading.gauge] = reading;
        this.showUntil = Date.now() + 6000;
        this.nextAutoPhotoAt = Math.max(this.nextAutoPhotoAt || 0, Date.now() + 8000);
        if (rolled) this.rollValue(reading.value);
      }
      // "Can't read" is shown, not only said: the lens plays a come-closer cue so the wearer actually moves in.
      if (said && /can['’]?t read|cannot read|move closer|확인할 수 없|읽을 수 없|가까이/i.test(said.text) && said.text !== this.closerText) {
        this.closerText = said.text;
        this.closerUntil = Date.now() + 3000;
      }
      if (said) {
        const last = said.text.trim().split(/(?<=[.!?])\s+/).pop() || '';
        const short = last.length > 30 ? `${last.slice(0, 29)}…` : last;
        if (short !== this.data.lastAi) this.setData({ lastAi: short });
      }
      if (this.data.captionStatus !== source && (source === 'live' || !this.relayLive))
        this.setData({ captionStatus: source });
      if (!this.pageHidden && !this.data.cameraOpen) this.renderCaptions(Date.now());
    },
    renderCaptions(now) {
      const width = typeof window !== 'undefined' && window.innerWidth || this.windowInfo?.windowWidth || 448;
      const height = typeof window !== 'undefined' && window.innerHeight || this.windowInfo?.windowHeight || 170;
      if (this.captionWidth !== width || this.captionHeight !== height) {
        this.captionWidth = width;
        this.captionHeight = height;
        // The header, controls, padding and gaps take 62px. Each caption row takes 25px.
        this.reader.setLayout({
          columns: Math.max(8, Math.floor((width - 32) / 13)),
          lines: Math.max(1, Math.floor((height - 62) / 25)),
        });
      }
      const { speaker, lines, page, total, following } = this.reader.tick(now);
      const patch = changedFields(this.data, {
        captionSpeaker: speaker,
        captionPage: page,
        captionTotal: total,
        captionFollowing: following,
      });
      const displayed = this.data.captionLines;
      if (lines.length !== displayed.length || lines.some((line, index) => line !== displayed[index]))
        patch.captionLines = lines;
      if (Object.keys(patch).length) this.setData(patch);
    },
    async checkCaptionHistory(voice, signal) {
      if (signal.aborted || this.relayLive || this.captionRequest === voice) return;
      this.captionRequest = voice;
      try {
        const messages = await voice.getTranscripts({ signal });
        if (!signal.aborted) this.showCaptions(messages, 'history');
      } catch {
        if (!signal.aborted && !this.relayLive && !this.data.captionPage &&
            this.data.captionStatus !== 'Captions unavailable') {
          this.setData({ captionStatus: 'Captions unavailable' });
        }
      } finally {
        if (this.captionRequest === voice) this.captionRequest = null;
      }
    },
    async pollCaptions(sessionId, after, signal) {
      if (signal.aborted) return;
      let delay = 0;
      try {
        const frame = await this.backend.getCaptions({ sessionId, after, signal });
        if (signal.aborted) return;
        if (frame.revision > after && frame.messages.length) {
          this.liveRevision = frame.revision;
          this.showCaptions(frame.messages, 'live');
        }
        after = frame.revision;
        this.relayLive = this.liveRevision > 0 && frame.status === 'connected';
        if (frame.status === 'disconnected' || frame.status === 'failed') delay = 1000;
      } catch {
        if (signal.aborted) return;
        this.relayLive = false;
        delay = 1000;
      }
      // Keep just one request open. A new word returns immediately; silence returns a heartbeat.
      this.captionRetry = setTimeout(() => void this.pollCaptions(sessionId, after, signal), delay);
    },
    renderCall(state, speaking = false) {
      const elapsed = this.startedAt ? Math.floor((Date.now() - this.startedAt) / 1000) : 0;
      const minutes = String(Math.floor(elapsed / 60)).padStart(2, '0');
      const seconds = String(elapsed % 60).padStart(2, '0');
      const patch = changedFields(this.data, {
        ...presentCall(state, speaking, {}, configuration.provider),
        micMuted: state.microphoneMuted,
        micSuppressed: state.microphoneSuppressed,
        speakerMuted: state.speakerMuted,
        clock: `${minutes}:${seconds}`,
      });
      if (patch.canControl === false || (state.microphoneSuppressed && this.data.voiceFocus === 'microphone'))
        patch.voiceFocus = 'end';
      if (Object.keys(patch).length) this.setData(patch);
    },
    async connect() {
      const now = Date.now();
      if (this.unloaded || this.pageHidden || this.data.closing || this.data.active || this.data.busy || this.photoController || now < this.nextStartAt || now < this.nextControlAt) return;
      // Some hosts deliver both a temple key and a tap for one press.
      this.nextStartAt = now + 350;
      if (this.data.photoFirstTrial) return this.takePhoto(true);
      return this.startVoice();
    },
    async startVoice(preCallController) {
      this.press('start');
      this.clearLevelTimer(Boolean(preCallController));
      this.detachVoice();
      this.liveRevision = 0;
      this.reader = createCaptionReader();
      this.captionWidth = this.captionHeight = 0;
      this.photoNoticeUntil = 0;
      this.relayLive = false;
      this.setData({
        captionSpeaker: '', captionLines: [], captionPage: 0, readingCaptions: false, controlFocus: 'photo', voiceFocus: 'end',
        captionTotal: 0, captionFollowing: true, reviewAfterCall: false, captionStatus: '', photoReady: false,
        photoStatus: preCallController ? 'Starting voice…' : '',
      });
      this.startedAt = 0;
      this.speakingUntil = 0;
      const backend = this.backend;
      let captionSessionId;
      const voice = createAgoraVoiceSession({
        backend: {
          ...backend,
          async createSession(options) {
            const reservation = await backend.createSession({ ...options, captionMode: 'relay' });
            if (reservation.captionMode === 'relay') captionSessionId = reservation.id;
            return reservation;
          },
        },
        timeout: 45000,
        microphoneMode: configuration.microphoneMode ?? 'full-duplex',
        ...(configuration.localTools
          ? {
              tools: createCallTools((color) => {
                if (!this.unloaded && this.voice === voice) this.setData({ orbColor: color });
              }),
            }
          : {}),
      });
      this.voice = voice;
      this.update = () => {
        if (this.unloaded || this.voice !== voice) return;
        const state = voice.getState();
        if (state.lifecycle !== 'running') {
          this.clearLevelTimer(state.lifecycle === 'starting' && preCallController != null && this.photoController === preCallController);
          this.speakingUntil = 0;
        }
        this.renderCall(state, Date.now() < this.speakingUntil);
      };
      voice.addEventListener('statechange', this.update);
      try {
        await voice.start();
        if (this.unloaded || this.voice !== voice || voice.getState().lifecycle !== 'running') return;
        this.startedAt = Date.now();
        this.levelTimer = setInterval(() => this.refreshAudio(voice), 160);
        this.captionController = new AbortController();
        const signal = this.captionController.signal;
        if (captionSessionId) {
          this.photoSessionId = captionSessionId;
          this.setData({ photoReady: true });
          void this.pollCaptions(captionSessionId, 0, signal);
        }
        this.captionTimer = setInterval(() => void this.checkCaptionHistory(voice, signal), 3000);
        this.refreshAudio(voice);
      } catch {
        if (this.voice === voice) this.update();
      }
    },
    refreshAudio(voice) {
      if (this.unloaded || this.voice !== voice) return;
      const state = voice.getState();
      const audible = state.audio === 'running' && state.media === 'connected';
      const levels = audible ? voice.getAudioLevels() : { local: -60, remote: -60 };
      if (audible && !state.speakerMuted && levels.remote > -46)
        this.speakingUntil = Date.now() + 450;
      if (!audible || state.speakerMuted) this.speakingUntil = 0;
      const speaking = Date.now() < this.speakingUntil;
      // Listening ring: the wearer's mic level pulls the ring in (65 px quiet, 44 px loud).
      // Attack fast, release slow, so it breathes instead of flickering.
      const target = audible && !state.microphoneMuted ? Math.min(1, Math.max(0, (levels.local + 50) / 30)) : 0;
      const prev = this.micLevel || 0;
      this.micLevel = prev + (target - prev) * (target > prev ? 0.85 : 0.45);
      const focus = Math.round(this.micLevel * 5);
      if (focus !== this.data.micFocus) this.setData({ micFocus: focus });
      this.renderCall(state, speaking);
    },

    press(control) {
      if (this.pressTimer != null) clearTimeout(this.pressTimer);
      this.setData({ pressed: control });
      this.pressTimer = setTimeout(() => {
        this.pressTimer = null;
        if (!this.unloaded) this.setData({ pressed: '' });
      }, 220);
    },
    // The primary button also serves clients that bind the SDK’s original action.
    activateOrb() {
      if (this.data.canControl && this.data.photoReady) {
        this.activatePhotoControl();
        return;
      }
      const action = this.data.orbAction;
      if (!action || this.unloaded || this.data.closing) return;
      if (action === 'start') void this.connect();
      else if (action === 'resume') void this.resumeAudio();
      else if (action === 'soundOn') this.toggleSpeaker();
      else this.toggleMicrophone();
      this.press('orb');
    },
    toggleMicrophone() {
      if (!this.data.canControl || this.data.micSuppressed) return;
      this.press('microphone');
      this.voice?.setMicrophoneMuted(!this.data.micMuted);
    },
    toggleSpeaker() {
      if (!this.data.canControl) return;
      this.press('speaker');
      this.voice?.setSpeakerMuted(!this.data.speakerMuted);
    },
    async resumeAudio() {
      const voice = this.voice;
      if (!this.data.canResume || !voice) return;
      this.press('resume');
      try {
        await voice.resumeAudio();
      } catch {
        if (!this.unloaded && this.voice === voice && this.data.canResume)
          this.setData({ hint: copy.resumeHint });
      }
    },
    stop() {
      if (this.data.captionPage || this.data.readingCaptions) {
        this.setData({ reviewAfterCall: this.data.captionPage > 0, readingCaptions: false, controlFocus: 'start' });
      }
      this.press('end');
      this.clearLevelTimer();
      void this.stopVoice();
    },
  };
</script>
<page>
  <view class="screen" bindtap="tapLens">
    <view class="reticle">
      <view class="tick t-top" style="transform: translateY({{mTopY}}px) scale({{mTick}});"></view>
      <view class="tick t-bottom" style="transform: translateY({{mBotY}}px) scale({{mTick}});"></view>
      <view class="tick t-left" style="transform: translateX({{mLeftX}}px) scale({{mTick}});"></view>
      <view class="tick t-right" style="transform: translateX({{mRightX}}px) scale({{mTick}});"></view>
      <view class="dot" style="transform: scale({{mDot}});"></view>
      <image class="ring" src="{{ringSrc}}" mode="aspectFit" style="transform: scale({{mRing}});" />
      <image ink:if="{{iconSrc}}" class="icon" src="{{iconSrc}}" mode="aspectFit" style="transform: scale({{mIcon}});" />
    </view>
    <view class="choice" style="transform: translate({{mChoiceXN}}px, 0) scale({{mChoice}});"><image class="choice-ring" src="/assets/ring-choice.svg" mode="aspectFit" /><image class="choice-icon" src="/assets/icon-flag.svg" mode="aspectFit" /></view>
    <view class="choice" style="transform: translate({{mChoiceX}}px, 0) scale({{mChoice}});"><image class="choice-ring" src="/assets/ring-choice.svg" mode="aspectFit" /><image class="choice-icon" src="/assets/icon-check.svg" mode="aspectFit" /></view>
    <image class="mic-ring" src="/assets/ring.svg" mode="aspectFit" style="transform: scale({{mMicRing}});" />
    <image class="mic-icon" src="/assets/microphone.svg" mode="aspectFit" style="transform: scale({{mMic}});" />
    <view class="menu">
      <text class="row" style="transform: translateY({{mY0}}px) scale({{mS0}});">{{row0}}</text>
      <text class="row" style="transform: translateY({{mY1}}px) scale({{mS1}});">{{row1}}</text>
      <text class="row" style="transform: translateY({{mY2}}px) scale({{mS2}});">{{row2}}</text>
      <text class="row" style="transform: translateY({{mY3}}px) scale({{mS3}});">{{row3}}</text>
      <text class="row" style="transform: translateY({{mY4}}px) scale({{mS4}});">{{row4}}</text>
    </view>
    <view class="readout" style="transform: translateY({{mReadY}}px) scale({{mRead}});">
      <text class="line1">{{line1}}</text>
      <text class="line2">{{line2}}</text>
    </view>
  </view>
</page>
<style>
  /* Rounds lens v4 (Figma 12:2): icon-only reticle HUD. The Rokid lens is binary: every pixel is #40ff5e at full
     strength or off, so nothing uses opacity. Hierarchy comes from size, stroke weight (2.5 main, 1.5 secondary) and
     dashes. Elements hide by scaling to 0 and appear by scaling out of the reticle at (240,176). */
  .screen { position: relative; width: 480px; height: 352px; }
  .reticle, .ring, .tick, .dot, .icon, .choice, .readout { position: absolute; }
  .reticle { left: 210px; top: 146px; width: 60px; height: 60px; }
  .dot { left: 28px; top: 28px; width: 4px; height: 4px; border-radius: 2px; background-color: #40ff5e;
    transition: transform 250ms cubic-bezier(0.65, 0, 0.35, 1); }
  .tick { background-color: #40ff5e; transition: transform 250ms cubic-bezier(0.65, 0, 0.35, 1); }
  .t-top { left: 29px; top: 10px; width: 1.5px; height: 8px; }
  .t-bottom { left: 29px; top: 42px; width: 1.5px; height: 8px; }
  .t-left { left: 10px; top: 29px; width: 8px; height: 1.5px; }
  .t-right { left: 42px; top: 29px; width: 8px; height: 1.5px; }
  .hud-lock .t-top { transform: translateY(6px); }
  .hud-lock .t-bottom { transform: translateY(-6px); }
  .hud-lock .t-left { transform: translateX(6px); }
  .hud-lock .t-right { transform: translateX(-6px); }
  .ring {
    left: 8px; top: 8px; width: 44px; height: 44px; border-radius: 22px;
    border-width: 2.5px; border-style: solid; border-color: #40ff5e;
    transform: scale(0); transition: transform 400ms cubic-bezier(0.65, 0, 0.35, 1);
  }
  .hud-lock .ring { transform: scale(1); border-style: dashed; border-width: 1.5px; }
  .hud-ok .ring, .hud-over .ring, .hud-flag .ring, .hud-fix .ring, .hud-failed .ring { transform: scale(1); }
  .hud-ok .tick, .hud-over .tick, .hud-flag .tick, .hud-fix .tick, .hud-failed .tick { transform: scale(0); }
  .hud-ok .dot, .hud-over .dot, .hud-flag .dot, .hud-fix .dot, .hud-failed .dot { transform: scale(0); }
  .icon {
    left: 18px; top: 18px; width: 24px; height: 24px; --image-svg-tint: #40ff5e;
    transform: scale(0); transition: transform 300ms cubic-bezier(0.65, 0, 0.35, 1);
  }
  .hud-ok .i-check, .hud-over .i-warn, .hud-failed .i-warn, .hud-flag .i-flag, .hud-fix .i-pencil { transform: scale(1); }
  .readout {
    left: 48px; top: 214px; width: 384px; flex-direction: column; align-items: center;
    transform: translateY(-38px) scale(0);
    transition: transform 350ms cubic-bezier(0.65, 0, 0.35, 1);
  }
  .hud-ok .readout, .hud-over .readout, .hud-flag .readout, .hud-fix .readout { transform: translateY(0) scale(1); }
  .line1 { font-size: 40px; line-height: 46px; font-weight: 700; color: #40ff5e; text-align: center; }
  .line2 { font-size: 20px; line-height: 26px; font-weight: 400; color: #40ff5e; text-align: center; }
  .choice {
    left: 216px; top: 152px; width: 48px; height: 48px; border-radius: 24px; align-items: center; justify-content: center;
    border-width: 2.5px; border-style: solid; border-color: #40ff5e;
    transform: translate(0, 0) scale(0);
    transition: transform 300ms cubic-bezier(0.65, 0, 0.35, 1);
  }
  .c-right { border-width: 1.5px; border-style: dashed; transition-delay: 40ms; }
  .choice-icon { width: 22px; height: 22px; --image-svg-tint: #40ff5e; }
  .hud-over .c-left { transform: translate(-100px, 0) scale(1); }
  .hud-over .c-right { transform: translate(100px, 0) scale(1); }
  /* Listening (Figma "Rounds v4 7 듣는 중"): a mic in a ring 122 px below the reticle. Only the ring moves. */
  .mic-ring, .mic-icon { position: absolute; }
  .mic-ring {
    left: 207.5px; top: 265.5px; width: 65px; height: 65px; border-radius: 32.5px;
    border-width: 2.5px; border-style: solid; border-color: #40ff5e;
    transition: transform 160ms cubic-bezier(0.65, 0, 0.35, 1);
  }
  .mic-ring.focus-0 { transform: scale(1.000); }
  .mic-ring.focus-1 { transform: scale(0.935); }
  .mic-ring.focus-2 { transform: scale(0.871); }
  .mic-ring.focus-3 { transform: scale(0.806); }
  .mic-ring.focus-4 { transform: scale(0.742); }
  .mic-ring.focus-5 { transform: scale(0.677); }
  .mic-icon { left: 229px; top: 287px; width: 22px; height: 22px; --image-svg-tint: #40ff5e; }
  .hud-lock .mic-ring, .hud-ok .mic-ring, .hud-over .mic-ring, .hud-flag .mic-ring, .hud-fix .mic-ring,
  .hud-idle .mic-ring, .hud-failed .mic-ring,
  .hud-lock .mic-icon, .hud-ok .mic-icon, .hud-over .mic-icon, .hud-flag .mic-icon, .hud-fix .mic-icon,
  .hud-idle .mic-icon, .hud-failed .mic-icon { display: none; }
  .ring { left: 8px; top: 8px; width: 44px; height: 44px; border-width: 0; transition: none; }
  .tick, .dot, .icon, .readout, .choice, .mic-ring, .mic-icon { transition: none; }
  .dot { transform: scale(1); }
  .icon { left: 18px; top: 18px; width: 24px; height: 24px; }
  .choice { border-width: 0; }
  .choice-ring { position: absolute; left: 0; top: 0; width: 48px; height: 48px; }
  .mic-ring { border-width: 0; left: 207px; top: 265px; width: 66px; height: 66px; }
  .mic-icon { left: 225px; top: 283px; width: 30px; height: 30px; }
  .readout { left: 0; top: 267px; width: 480px; flex-direction: column; align-items: center; }
  .line1 { font-size: 40px; line-height: 48px; font-weight: 700; }
  .line2 { font-size: 24px; line-height: 29px; font-weight: 400; }
  .menu { position: absolute; left: 0; top: 0; width: 480px; height: 352px; }
  .row { position: absolute; left: 0; top: 152px; width: 480px; height: 48px; font-size: 40px; line-height: 48px;
    font-weight: 700; color: #40ff5e; text-align: center; }
</style>
