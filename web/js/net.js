// WebSocket client with heartbeat, idempotent seq, and iOS Safari lifecycle handling.
// Never sends Leave on pagehide/beforeunload/visibilitychange.

export const PROTOCOL_VERSION = 8;
export const PING_INTERVAL_MS = 5_000;
export const IDLE_TIMEOUT_MS = 15_000;

const SESSION_KEY = "sa_mobile_session_v1";
const BACKOFF_MS = [1_500, 2_000, 3_000];

// In the meeting point many rooms share one address, and this code tells them apart.
const roomCode = () => new URLSearchParams(window.location.search).get("s") ?? "";

export function wsUrl() {
  const scheme = window.location.protocol === "https:" ? "wss:" : "ws:";
  const code = roomCode();
  return `${scheme}//${window.location.host}/ws${code ? `?s=${encodeURIComponent(code)}` : ""}`;
}

// Where the saved seat is worth something.
const place = () => window.location.host + roomCode();

export class NetClient {
  constructor(handlers) {
    this._handlers = handlers;
    this._ws = null;
    this._seq = 0;
    this._session = this._loadSession();
    this._pingTimer = null;
    this._idleTimer = null;
    this._retryTimer = null;
    this._retryAttempt = 0;
    this._wantConnected = false;
    this._closingExplicitly = false;
    this._bindLifecycle();
  }

  hasSavedSession() {
    return Boolean(this._session && this._session.session_token && this._session.host === place());
  }

  join(name, password, character) {
    this._clearSession();
    this._seq = 0;
    this._retryAttempt = 0;
    this._closingExplicitly = false;
    this._wantConnected = true;
    const cleanPass = password && password.length > 0 ? password : null;
    this._open({
      kind: "join",
      name,
      password: cleanPass,
      host_token: null,
      character: typeof character === "number" ? character : null,
    });
  }

  resume() {
    if (!this.hasSavedSession()) return false;
    this._retryAttempt = 0;
    this._closingExplicitly = false;
    this._wantConnected = true;
    this._open({ kind: "resume", session_token: this._session.session_token });
    return true;
  }

  sendRoom(command) {
    if (!this._ws || this._ws.readyState !== WebSocket.OPEN) {
      this._handlers.onRefused("connection_lost");
      return;
    }
    this._seq += 1;
    this._saveSession();
    this._send({ type: "command", seq: this._seq, command });
  }

  leaveExplicitly() {
    this._closingExplicitly = true;
    this._wantConnected = false;
    this._stopTimers();
    if (this._ws && this._ws.readyState === WebSocket.OPEN) {
      this._seq += 1;
      this._send({ type: "command", seq: this._seq, command: { kind: "leave" } });
    }
    this._clearSession();
    this._closeSocket();
    this._handlers.onEnded("");
  }

  abortReconnect() {
    this._closingExplicitly = true;
    this._wantConnected = false;
    this._stopTimers();
    this._clearSession();
    this._closeSocket();
    this._handlers.onEnded("");
  }

  _open(entry) {
    this._stopTimers();
    this._closeSocket();
    let socket;
    try {
      socket = new WebSocket(wsUrl());
    } catch {
      this._scheduleReconnect();
      return;
    }
    this._ws = socket;

    socket.addEventListener("open", () => {
      if (this._ws !== socket) return;
      this._resetIdleTimer();
      this._send({ type: "hello", protocol: PROTOCOL_VERSION, entry });
      this._startPingTimer();
    });

    socket.addEventListener("message", (event) => {
      if (this._ws !== socket) return;
      this._resetIdleTimer();
      let msg;
      try {
        msg = JSON.parse(String(event.data));
      } catch {
        return;
      }
      this._handleMessage(msg);
    });

    socket.addEventListener("close", () => {
      if (this._ws !== socket) return;
      this._ws = null;
      this._stopPingIdle();
      if (this._closingExplicitly) return;
      if (this._wantConnected && this.hasSavedSession()) {
        this._scheduleReconnect();
      } else if (this._wantConnected) {
        this._wantConnected = false;
        this._handlers.onEnded("unreachable");
      }
    });

    socket.addEventListener("error", () => {
      // Close event handles cleanup and reconnection.
    });
  }

  _handleMessage(msg) {
    switch (msg.type) {
      case "welcome":
        this._retryAttempt = 0;
        this._seq = Math.max(this._seq, Number(msg.last_seq) || 0);
        this._session = {
          host: place(),
          session_token: msg.session_token,
          me: msg.me,
          last_seq: this._seq,
        };
        this._saveSession();
        this._handlers.onReconnecting(false);
        this._handlers.onWelcome(msg);
        break;
      case "closing":
        this._wantConnected = false;
        this._closingExplicitly = true;
        this._stopTimers();
        this._clearSession();
        this._closeSocket();
        this._handlers.onReconnecting(false);
        this._handlers.onEnded(msg.code || "connection_lost");
        break;
      case "room_changed":
        this._handlers.onRoomChanged(msg.room);
        break;
      case "match_started":
        this._handlers.onMatchStarted(msg.start);
        break;
      case "match_updated":
        this._handlers.onMatchUpdated(msg.events || [], msg.view);
        break;
      case "reply":
        if (msg.error) {
          this._handlers.onRefused(msg.error);
        }
        break;
      case "pong":
        break;
      default:
        break;
    }
  }

  _send(payload) {
    if (!this._ws || this._ws.readyState !== WebSocket.OPEN) return;
    try {
      this._ws.send(JSON.stringify(payload));
    } catch {
      // Socket close listener handles reconnection.
    }
  }

  _startPingTimer() {
    this._stopPing();
    this._pingTimer = window.setInterval(() => {
      this._send({ type: "ping" });
    }, PING_INTERVAL_MS);
  }

  _resetIdleTimer() {
    if (this._idleTimer !== null) window.clearTimeout(this._idleTimer);
    this._idleTimer = window.setTimeout(() => {
      if (this._ws) {
        this._closeSocket();
      }
      if (this._wantConnected && this.hasSavedSession()) {
        this._scheduleReconnect();
      }
    }, IDLE_TIMEOUT_MS);
  }

  _scheduleReconnect() {
    if (!this._wantConnected || !this.hasSavedSession() || this._retryTimer !== null) return;
    this._handlers.onReconnecting(true);
    const delay = BACKOFF_MS[Math.min(this._retryAttempt, BACKOFF_MS.length - 1)];
    this._retryAttempt += 1;
    this._retryTimer = window.setTimeout(() => {
      this._retryTimer = null;
      if (this._wantConnected && this.hasSavedSession()) {
        this._open({ kind: "resume", session_token: this._session.session_token });
      }
    }, delay);
  }

  _stopPing() {
    if (this._pingTimer !== null) {
      window.clearInterval(this._pingTimer);
      this._pingTimer = null;
    }
  }

  _stopPingIdle() {
    this._stopPing();
    if (this._idleTimer !== null) {
      window.clearTimeout(this._idleTimer);
      this._idleTimer = null;
    }
  }

  _stopTimers() {
    this._stopPingIdle();
    if (this._retryTimer !== null) {
      window.clearTimeout(this._retryTimer);
      this._retryTimer = null;
    }
  }

  _closeSocket() {
    const old = this._ws;
    this._ws = null;
    if (old) {
      try {
        old.close();
      } catch {
        // Ignore close errors on dead sockets.
      }
    }
  }

  _bindLifecycle() {
    const tryResume = () => {
      if (!this._wantConnected || !this.hasSavedSession()) return;
      if (!this._ws || this._ws.readyState === WebSocket.CLOSED || this._ws.readyState === WebSocket.CLOSING) {
        if (this._retryTimer !== null) {
          window.clearTimeout(this._retryTimer);
          this._retryTimer = null;
        }
        this._open({ kind: "resume", session_token: this._session.session_token });
      }
    };
    document.addEventListener("visibilitychange", () => {
      if (document.visibilityState === "visible") tryResume();
    });
    window.addEventListener("pageshow", tryResume);
    window.addEventListener("online", tryResume);
  }

  _loadSession() {
    try {
      const raw = window.sessionStorage.getItem(SESSION_KEY);
      if (!raw) return null;
      const parsed = JSON.parse(raw);
      return parsed && parsed.host === place() ? parsed : null;
    } catch {
      return null;
    }
  }

  _saveSession() {
    if (!this._session) return;
    this._session.last_seq = this._seq;
    try {
      window.sessionStorage.setItem(SESSION_KEY, JSON.stringify(this._session));
    } catch {
      // Private mode quota errors are non-fatal.
    }
  }

  _clearSession() {
    this._session = null;
    try {
      window.sessionStorage.removeItem(SESSION_KEY);
    } catch {
      // Ignore storage errors.
    }
  }
}
