/**
 * Install the service worker (sw/service-worker.js, built as /sw.js) so the
 * app opens with no network and can be added to the iPad's Home Screen.
 *
 * Only in a built release: the development server rebuilds files on every
 * change, and a worker serving old copies would get in the way.
 */
export function registerServiceWorker(): void {
  if (!import.meta.env.PROD || typeof navigator === "undefined" || !("serviceWorker" in navigator)) return;
  const register = () => {
    navigator.serviceWorker.register("/sw.js").catch((error: unknown) => {
      console.warn("The app could not be set up for offline use.", error);
    });
  };
  if (document.readyState === "complete") register();
  else window.addEventListener("load", register, { once: true });
}
