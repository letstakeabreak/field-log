// Browser stand-in for Ink's WHIPSession, so the simulator can start a real call.
// Covers only what src/session.js uses: peerConnection, connect, waitForConnection, close.
if (typeof globalThis.WHIPSession !== 'function') {
  globalThis.WHIPSession = class WHIPSession {
    constructor(endpoint, options = {}) {
      this._endpoint = String(endpoint);
      this._options = options;
      this._resource = null;
      this.peerConnection = new RTCPeerConnection(options.rtcConfiguration);
    }

    async connect({ signal } = {}) {
      const pc = this.peerConnection;
      await pc.setLocalDescription(await pc.createOffer());
      // WHIP has no trickle here: wait for ICE gathering so the offer carries candidates.
      if (pc.iceGatheringState !== 'complete') {
        await new Promise((resolve) => {
          const done = () => {
            if (pc.iceGatheringState !== 'complete') return;
            pc.removeEventListener('icegatheringstatechange', done);
            resolve();
          };
          pc.addEventListener('icegatheringstatechange', done);
          setTimeout(resolve, 3000);
        });
      }
      const headers = { 'Content-Type': 'application/sdp' };
      const authorization = await this._options.authorization?.();
      if (authorization) headers.Authorization = authorization;
      const response = await fetch(this._endpoint, {
        method: 'POST',
        headers,
        body: pc.localDescription.sdp,
        signal,
      });
      if (!response.ok) throw new Error(`WHIP offer was rejected (${response.status}).`);
      const location = response.headers.get('Location');
      if (location) this._resource = new URL(location, this._endpoint).href;
      await pc.setRemoteDescription({ type: 'answer', sdp: await response.text() });
    }

    waitForConnection({ signal, timeout = 15000 } = {}) {
      const pc = this.peerConnection;
      return new Promise((resolve, reject) => {
        const finish = (error) => {
          clearTimeout(timer);
          pc.removeEventListener('connectionstatechange', check);
          signal?.removeEventListener('abort', aborted);
          error ? reject(error) : resolve();
        };
        const check = () => {
          if (pc.connectionState === 'connected') finish();
          else if (pc.connectionState === 'failed' || pc.connectionState === 'closed')
            finish(new Error('The media connection failed.'));
        };
        const aborted = () => finish(new DOMException('Aborted', 'AbortError'));
        const timer = setTimeout(
          () => finish(new Error('The media connection timed out.')),
          timeout,
        );
        pc.addEventListener('connectionstatechange', check);
        signal?.addEventListener('abort', aborted, { once: true });
        check();
      });
    }

    async close() {
      const resource = this._resource;
      this._resource = null;
      this.peerConnection.close();
      if (!resource) return;
      const headers = {};
      const authorization = await this._options.authorization?.().catch(() => undefined);
      if (authorization) headers.Authorization = authorization;
      await fetch(resource, { method: 'DELETE', headers }).catch(() => {});
    }
  };
}
