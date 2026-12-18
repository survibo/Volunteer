import { isInAppBrowser } from './detectBrowser'

// 브라우저가 주는 설치 이벤트는 화면이 그려지기 전에 올 수 있어서 모듈이 로드될 때부터 받아 둔다.
let deferredPrompt = null
let installed = false
const listeners = new Set()

function emit() {
  listeners.forEach((listener) => listener())
}

window.addEventListener('beforeinstallprompt', (event) => {
  event.preventDefault()
  deferredPrompt = event
  emit()
})

window.addEventListener('appinstalled', () => {
  deferredPrompt = null
  installed = true
  emit()
})

export function subscribeInstall(listener) {
  listeners.add(listener)
  return () => listeners.delete(listener)
}

// 'native': 버튼 한 번으로 설치 가능 / 'manual': 브라우저 메뉴로 직접 설치 / 'none': 안내할 것이 없음
export function getInstallMode() {
  if (installed || isStandalone() || isInAppBrowser()) return 'none'
  if (deferredPrompt) return 'native'
  return getInstallPlatform() === 'desktop' ? 'none' : 'manual'
}

export async function promptInstall() {
  if (!deferredPrompt) return false

  deferredPrompt.prompt()
  const { outcome } = await deferredPrompt.userChoice
  deferredPrompt = null
  emit()
  return outcome === 'accepted'
}

export function isStandalone() {
  return (
    window.matchMedia('(display-mode: standalone)').matches ||
    navigator.standalone === true
  )
}

export function isIOS() {
  return (
    /iphone|ipad|ipod/i.test(navigator.userAgent) ||
    (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1)
  )
}

export function getInstallPlatform() {
  if (isIOS()) {
    return /crios|fxios|edgios/i.test(navigator.userAgent) ? 'ios-other' : 'ios-safari'
  }
  if (/android/i.test(navigator.userAgent)) return 'android'
  return 'desktop'
}
