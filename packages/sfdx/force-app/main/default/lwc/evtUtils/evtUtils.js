/**
 * Shared helpers for the EvtTrackr components.
 */

/**
 * Turns an Apex, LDS or JavaScript error into a message a person can read.
 * @param {*} error
 * @returns {string}
 */
export function reduceError(error) {
  if (!error) {
    return "Unknown error";
  }
  if (Array.isArray(error)) {
    return error.map(reduceError).join(", ");
  }
  if (typeof error === "string") {
    return error;
  }
  if (error.body) {
    if (Array.isArray(error.body)) {
      return error.body.map((e) => e.message).join(", ");
    }
    if (typeof error.body.message === "string") {
      return error.body.message;
    }
  }
  if (typeof error.message === "string") {
    return error.message;
  }
  return "Unknown error";
}

/**
 * Reads a query string parameter from the current page URL.
 * @param {string} name
 * @returns {string|null}
 */
export function readQueryParam(name) {
  try {
    return new URL(window.location.href).searchParams.get(name);
  } catch {
    return null;
  }
}

const EMAIL_PATTERN =
  /^[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}$/;

/**
 * Light client-side email check. The server validates again.
 * @param {string} value
 * @returns {boolean}
 */
export function isValidEmail(value) {
  return (
    typeof value === "string" &&
    value.length <= 254 &&
    EMAIL_PATTERN.test(value.trim())
  );
}
