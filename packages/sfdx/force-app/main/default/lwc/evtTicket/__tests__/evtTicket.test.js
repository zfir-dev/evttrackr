import { createElement } from "lwc";
import EvtTicket from "c/evtTicket";
import getTicket from "@salesforce/apex/EvtRegistrationController.getTicket";
import { loadScript } from "lightning/platformResourceLoader";

jest.mock(
  "@salesforce/apex/EvtRegistrationController.getTicket",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock("lightning/platformResourceLoader", () => ({
  loadScript: jest.fn()
}));

const TICKET = {
  code: "3F9A-0C21-B7E4-58D0",
  attendeeName: "Sam Example",
  status: "Registered",
  eventName: "Harbour Lights Meetup",
  startDateTime: "2027-01-15T16:00:00.000Z",
  venue: "Example Hall"
};

const flushPromises = async () => {
  for (let i = 0; i < 5; i++) {
    // eslint-disable-next-line no-await-in-loop
    await Promise.resolve();
  }
};

function mount(props = {}) {
  const element = createElement("c-evt-ticket", { is: EvtTicket });
  Object.assign(element, props);
  document.body.appendChild(element);
  return element;
}

function $(element, id) {
  return element.shadowRoot.querySelector(`[data-id="${id}"]`);
}

describe("c-evt-ticket", () => {
  let qr;

  beforeEach(() => {
    qr = {
      addData: jest.fn(),
      make: jest.fn(),
      createDataURL: jest.fn(() => "data:image/gif;base64,R0lGOD")
    };
    window.qrcode = jest.fn(() => qr);
    loadScript.mockResolvedValue();
  });

  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    window.history.replaceState({}, "", "/");
    delete window.qrcode;
    jest.clearAllMocks();
  });

  it("shows the ticket and draws its QR code from the code", async () => {
    getTicket.mockResolvedValue(TICKET);
    const element = mount({ ticketCode: TICKET.code });
    await flushPromises();

    expect(getTicket).toHaveBeenCalledWith({ code: TICKET.code });
    expect(loadScript).toHaveBeenCalledWith(
      expect.anything(),
      expect.stringMatching(/qrcode\.js$/)
    );
    expect(window.qrcode).toHaveBeenCalledWith(0, "M");
    expect(qr.addData).toHaveBeenCalledWith(TICKET.code);
    expect($(element, "qr").src).toBe("data:image/gif;base64,R0lGOD");
    expect($(element, "qr").alt).toBe("QR code for ticket 3F9A-0C21-B7E4-58D0");
    expect($(element, "event-name").textContent).toBe("Harbour Lights Meetup");
    expect($(element, "code").textContent).toBe(TICKET.code);
    expect($(element, "status").className).toContain("slds-theme_info");
  });

  it("reads the code from the URL", async () => {
    window.history.replaceState({}, "", "/EvtTicket?code=3f9a0c21b7e458d0");
    getTicket.mockResolvedValue({ ...TICKET, status: "Checked In" });
    const element = mount();
    await flushPromises();

    expect(getTicket).toHaveBeenCalledWith({ code: "3f9a0c21b7e458d0" });
    expect($(element, "status").className).toContain("slds-theme_success");
  });

  it("explains when no code is given", async () => {
    const element = mount();
    await flushPromises();
    expect(getTicket).not.toHaveBeenCalled();
    expect($(element, "error").textContent).toBe("No ticket code was given.");
  });

  it("shows the server error for an unknown code", async () => {
    getTicket.mockRejectedValue({ body: { message: "Ticket not found." } });
    const element = mount({ ticketCode: "0000-0000-0000-0000" });
    await flushPromises();
    expect($(element, "error").textContent).toBe("Ticket not found.");
    expect($(element, "qr")).toBeNull();
  });

  it("falls back to a plain badge for an unexpected status", async () => {
    getTicket.mockResolvedValue({ ...TICKET, status: "Something Else" });
    const element = mount({ ticketCode: TICKET.code });
    await flushPromises();
    expect($(element, "status").className).toBe("slds-badge");
  });
});
