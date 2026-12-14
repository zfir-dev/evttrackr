// Jest stand-in for lightning/mobileCapabilities. Tests replace
// getBarcodeScanner with their own scanner through mockReturnValue.
export const getBarcodeScanner = jest.fn(() => ({
  isAvailable: () => false,
  barcodeTypes: { QR: "qr" },
  beginCapture: jest.fn(),
  endCapture: jest.fn()
}));
