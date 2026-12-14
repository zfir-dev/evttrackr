import { createElement } from "lwc";
import EvtCheckIn from "c/evtCheckIn";
import checkIn from "@salesforce/apex/EvtCheckInController.checkIn";
import { getBarcodeScanner } from "lightning/mobileCapabilities";

jest.mock(
  "@salesforce/apex/EvtCheckInController.checkIn",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const flushPromises = async () => {
  for (let i = 0; i < 6; i++) {
    // eslint-disable-next-line no-await-in-loop
    await Promise.resolve();
  }
};

function scanner(overrides = {}) {
  return {
    isAvailable: () => true,
    barcodeTypes: { QR: "qr" },
    beginCapture: jest.fn(),
    endCapture: jest.fn(),
    ...overrides
  };
}

function mount() {
  const element = createElement("c-evt-check-in", { is: EvtCheckIn });
  document.body.appendChild(element);
  return element;
}

function $(element, id) {
  return element.shadowRoot.querySelector(`[data-id="${id}"]`);
}

const SUCCESS = {
  success: true,
  message: "Checked in.",
  code: "3F9A-0C21-B7E4-58D0",
  attendeeName: "Sam Example",
  eventName: "Harbour Lights Meetup",
  status: "Checked In",
  checkedInAt: "2027-01-15T16:05:00.000Z"
};

describe("c-evt-check-in", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("scans a QR code and checks the ticket in", async () => {
    const mobile = scanner();
    mobile.beginCapture.mockResolvedValue({
      type: "qr",
      value: "3F9A-0C21-B7E4-58D0"
    });
    getBarcodeScanner.mockReturnValue(mobile);
    checkIn.mockResolvedValue(SUCCESS);
    const element = mount();
    await flushPromises();

    expect($(element, "no-scanner")).toBeNull();
    $(element, "scan").click();
    await flushPromises();

    expect(mobile.beginCapture).toHaveBeenCalledWith(
      expect.objectContaining({ barcodeTypes: ["qr"] })
    );
    expect(checkIn).toHaveBeenCalledWith({ code: "3F9A-0C21-B7E4-58D0" });
    expect(mobile.endCapture).toHaveBeenCalled();
    expect($(element, "result").textContent).toContain("Checked in.");
    expect($(element, "result").className).toContain("slds-theme_success");
    expect($(element, "attendee").textContent).toBe("Sam Example");
  });

  it("shows a warning for a ticket that was already checked in", async () => {
    const mobile = scanner();
    mobile.beginCapture.mockResolvedValue({ value: "3F9A-0C21-B7E4-58D0" });
    getBarcodeScanner.mockReturnValue(mobile);
    checkIn.mockResolvedValue({
      ...SUCCESS,
      success: false,
      message: "Already checked in."
    });
    const element = mount();
    await flushPromises();

    $(element, "scan").click();
    await flushPromises();

    expect($(element, "result").textContent).toContain("Already checked in.");
    expect($(element, "result").className).toContain("slds-theme_warning");
  });

  it("does nothing when the scanner is dismissed", async () => {
    const mobile = scanner();
    mobile.beginCapture.mockRejectedValue({
      code: "USER_DISMISSED",
      message: "dismissed"
    });
    getBarcodeScanner.mockReturnValue(mobile);
    const element = mount();
    await flushPromises();

    $(element, "scan").click();
    await flushPromises();

    expect(checkIn).not.toHaveBeenCalled();
    expect($(element, "error")).toBeNull();
    expect(mobile.endCapture).toHaveBeenCalled();
  });

  it("reports scanner failures", async () => {
    const mobile = scanner();
    mobile.beginCapture.mockRejectedValue({
      code: "USER_DENIED_PERMISSION",
      message: "Camera permission denied"
    });
    getBarcodeScanner.mockReturnValue(mobile);
    const element = mount();
    await flushPromises();

    $(element, "scan").click();
    await flushPromises();

    expect($(element, "error").textContent).toBe("Camera permission denied");
  });

  it("falls back to manual entry without a scanner", async () => {
    getBarcodeScanner.mockReturnValue(scanner({ isAvailable: () => false }));
    checkIn.mockResolvedValue(SUCCESS);
    const element = mount();
    await flushPromises();

    expect($(element, "scan")).toBeNull();
    expect($(element, "no-scanner")).not.toBeNull();
    expect($(element, "manual").disabled).toBe(true);

    const input = $(element, "code");
    input.value = "3f9a 0c21 b7e4 58d0";
    input.dispatchEvent(new CustomEvent("change"));
    await flushPromises();
    expect($(element, "manual").disabled).toBe(false);

    $(element, "manual").click();
    await flushPromises();

    expect(checkIn).toHaveBeenCalledWith({ code: "3f9a 0c21 b7e4 58d0" });
    expect($(element, "result").textContent).toContain("Checked in.");
    expect($(element, "code").value).toBe("");
  });

  it("shows server errors", async () => {
    getBarcodeScanner.mockReturnValue(scanner({ isAvailable: () => false }));
    checkIn.mockRejectedValue({
      body: { message: "You do not have permission to check in tickets." }
    });
    const element = mount();
    await flushPromises();

    const input = $(element, "code");
    input.value = "3F9A-0C21-B7E4-58D0";
    input.dispatchEvent(new CustomEvent("change"));
    await flushPromises();
    $(element, "manual").click();
    await flushPromises();

    expect($(element, "error").textContent).toBe(
      "You do not have permission to check in tickets."
    );
  });
});
