extends RefCounted
## Fixed policy for this release candidate. Launch options, preferences and
## environment values cannot enable Internet accounts or local network races.
## Offline racing, saved best runs and deliberate file sharing remain available.

const ONLINE_ALLOWED: bool = false
const LAN_ALLOWED: bool = false
const SHARED_DRIVER_NAME: String = "Freund"
const ONLINE_STATUS: String = "Du fährst offline. Online-Rennen sind in dieser Version ausgeschaltet."
const LAN_STATUS: String = "Du fährst offline. WLAN-Rennen sind in dieser Version ausgeschaltet."
