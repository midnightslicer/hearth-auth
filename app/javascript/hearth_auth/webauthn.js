// Browser half of passkeys. The server sends options in the WebAuthn JSON
// shape (binary fields as base64url); these helpers turn them into the
// ArrayBuffers navigator.credentials wants, and turn the resulting
// credential back into JSON for the server to verify.

export function passkeysSupported() {
  return window.isSecureContext && typeof window.PublicKeyCredential === "function" && !!navigator.credentials
}

// What kind of device this is, for saying how its passkeys unlock. A guess
// from the browser's description of itself: only ever used for a hint.
// iPads describe themselves as Macs, so a "Mac" with a touch screen is one.
export function deviceKind() {
  const ua = navigator.userAgent || ""
  const platform = navigator.userAgentData?.platform || ""
  if (/iPhone|iPad|iPod/.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1)) return "apple_mobile"
  if (platform === "Android" || /Android/.test(ua)) return "android"
  if (platform === "macOS" || /Macintosh/.test(ua)) return "mac"
  if (platform === "Windows" || /Windows/.test(ua)) return "windows"
  return "other"
}

// Which hint fits: the device's own way to unlock, or "phone" when this
// computer can't keep a passkey itself (the browser then offers a QR code
// for a phone, or a password manager's). Null without passkey support.
export async function passkeyHintKey() {
  if (!passkeysSupported()) return null
  const kind = deviceKind()
  if (kind === "apple_mobile" || kind === "android") return kind
  // Unknown (not reported) means can't tell: the device's own hint is the better guess.
  if ((await clientCapabilities()).passkeyPlatformAuthenticator === false) return "phone"
  return kind
}

// What the browser can do with passkeys. getClientCapabilities() where the
// browser has it; older ones get the same answers from the older checks.
// (No polyfill: the gem's JavaScript has no dependencies to install.)
export async function clientCapabilities() {
  if (!passkeysSupported()) return {}
  if (typeof PublicKeyCredential.getClientCapabilities === "function") {
    try {
      return await PublicKeyCredential.getClientCapabilities()
    } catch {
      // Fall through to the older checks.
    }
  }
  const check = async (method) => {
    try {
      return typeof PublicKeyCredential[method] === "function" && !!(await PublicKeyCredential[method]())
    } catch {
      return false
    }
  }
  return {
    conditionalGet: await check("isConditionalMediationAvailable"),
    passkeyPlatformAuthenticator: await check("isUserVerifyingPlatformAuthenticatorAvailable")
  }
}

export async function conditionalMediationAvailable() {
  return (await clientCapabilities()).conditionalGet === true
}

// Both ceremonies take the server's options as WebAuthn JSON and return the
// credential as WebAuthn JSON. Browsers that can parse and serialize that
// themselves do; older ones use the converters at the bottom of this file.
export async function createPasskey(options) {
  const publicKey = typeof PublicKeyCredential.parseCreationOptionsFromJSON === "function"
    ? PublicKeyCredential.parseCreationOptionsFromJSON(options)
    : {
        ...options,
        challenge: decode(options.challenge),
        user: { ...options.user, id: decode(options.user.id) },
        excludeCredentials: (options.excludeCredentials || []).map((c) => ({ ...c, id: decode(c.id) }))
      }
  const credential = await navigator.credentials.create({ publicKey })
  if (typeof credential.toJSON === "function") return credential.toJSON()
  const response = credential.response
  return {
    id: credential.id,
    rawId: encode(credential.rawId),
    type: credential.type,
    response: {
      clientDataJSON: encode(response.clientDataJSON),
      attestationObject: encode(response.attestationObject),
      transports: typeof response.getTransports === "function" ? response.getTransports() : []
    }
  }
}

// `signal` lets a pending conditional (autofill) request be aborted when the
// person clicks the explicit passkey button instead.
export async function getPasskey(options, { conditional = false, signal } = {}) {
  const publicKey = typeof PublicKeyCredential.parseRequestOptionsFromJSON === "function"
    ? PublicKeyCredential.parseRequestOptionsFromJSON(options)
    : {
        ...options,
        challenge: decode(options.challenge),
        allowCredentials: (options.allowCredentials || []).map((c) => ({ ...c, id: decode(c.id) }))
      }
  const request = { publicKey, signal }
  if (conditional) request.mediation = "conditional"
  const credential = await navigator.credentials.get(request)
  if (typeof credential.toJSON === "function") return credential.toJSON()
  const response = credential.response
  return {
    id: credential.id,
    rawId: encode(credential.rawId),
    type: credential.type,
    response: {
      clientDataJSON: encode(response.clientDataJSON),
      authenticatorData: encode(response.authenticatorData),
      signature: encode(response.signature),
      userHandle: response.userHandle ? encode(response.userHandle) : null
    }
  }
}

// The Signal API: telling the password manager what the server knows, so it
// stops offering passkeys the account no longer has and shows the current
// email and name. Chrome and Safari have it; elsewhere these do nothing. The
// RP ID always comes from the server, never from location.hostname. A sync
// that fails is only a warning: the page works the same either way.

// A passkey the server doesn't recognize (removed from the account, or
// rejected as it was being added).
export async function signalUnknownCredential(rpId, credentialId) {
  if (!rpId || !base64url(credentialId)) return
  await signal("signalUnknownCredential", { rpId, credentialId })
}

// The passkeys this account still has: the password manager drops the rest.
export async function signalAllAcceptedCredentials(rpId, userId, credentialIds) {
  if (!rpId || !base64url(userId) || !credentialIds.every(base64url)) return
  await signal("signalAllAcceptedCredentials", { rpId, userId, allAcceptedCredentialIds: credentialIds })
}

// The account's current email and name, as the password manager shows them.
export async function signalCurrentUserDetails(rpId, userId, name, displayName) {
  if (!rpId || !base64url(userId) || !name) return
  await signal("signalCurrentUserDetails", { rpId, userId, name, displayName: displayName || name })
}

async function signal(method, details) {
  if (!window.PublicKeyCredential || typeof PublicKeyCredential[method] !== "function") return
  try {
    await PublicKeyCredential[method](details)
  } catch (error) {
    console.warn(`Hearth Auth: ${method} didn't sync`, error)
  }
}

// Unpadded base64url, as the Signal API insists on.
function base64url(value) {
  return typeof value === "string" && value.length > 0 && value.length % 4 !== 1 && /^[A-Za-z0-9_-]+$/.test(value)
}

// POSTs to the app with the page's CSRF token and returns the parsed JSON
// reply. A FormData body goes as a normal form post (so Rails nests
// user[...] fields); anything else is sent as JSON. A refusal throws an
// Error carrying the server's message and the HTTP `status`.
export async function postJSON(url, body = {}) {
  const token = document.querySelector("meta[name='csrf-token']")?.content
  const isForm = body instanceof FormData
  const headers = { Accept: "application/json", "X-CSRF-Token": token || "" }
  if (!isForm) headers["Content-Type"] = "application/json"
  const response = await fetch(url, {
    method: "POST",
    credentials: "same-origin",
    headers,
    body: isForm ? body : JSON.stringify(body)
  })
  const data = await response.json().catch(() => ({}))
  if (!response.ok) {
    const error = new Error(data.error || "Something went wrong. Please try again.")
    error.status = response.status
    throw error
  }
  return data
}

// Maps the DOMExceptions browsers throw to something a person can act on.
export function friendlyError(error) {
  switch (error?.name) {
    case "NotAllowedError":
      return "The passkey request was canceled or timed out."
    case "InvalidStateError":
      return "This device already has a passkey for your account."
    case "SecurityError":
      return "Passkeys need a secure (https) connection to this site."
    case "AbortError":
      return null
    default:
      return error?.message || "Something went wrong with the passkey."
  }
}

function decode(value) {
  const base64 = value.replace(/-/g, "+").replace(/_/g, "/")
  const padded = base64 + "=".repeat((4 - (base64.length % 4)) % 4)
  const binary = atob(padded)
  const bytes = new Uint8Array(binary.length)
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i)
  return bytes.buffer
}

function encode(buffer) {
  const bytes = new Uint8Array(buffer)
  let binary = ""
  for (let i = 0; i < bytes.length; i++) binary += String.fromCharCode(bytes[i])
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "")
}
