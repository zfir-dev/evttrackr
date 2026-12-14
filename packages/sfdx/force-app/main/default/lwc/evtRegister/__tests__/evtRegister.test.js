import { createElement } from "lwc";
import EvtRegister from "c/evtRegister";
import getEvent from "@salesforce/apex/EvtRegistrationController.getEvent";
import register from "@salesforce/apex/EvtRegistrationController.register";

jest.mock(
  "@salesforce/apex/EvtRegistrationController.getEvent",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/EvtRegistrationController.register",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/EvtRegistrationController.getTicket",
  () => ({ default: jest.fn(() => new Promise(() => {})) }),
  {
    virtual: true
  }
);

const EVENT = {
  id: "a01XX0000000001AAA",
  name: "Harbour Lights Meetup",
  description: "An evening of made-up talks.",
  startDateTime: "2027-01-15T16:00:00.000Z",
  venue: "Example Hall",
  spotsLeft: 3,
  isFull: false
};

const flushPromises = async () => {
  for (let i = 0; i < 5; i++) {
    // eslint-disable-next-line no-await-in-loop
    await Promise.resolve();
  }
};

function mount(props = {}) {
  const element = createElement("c-evt-register", { is: EvtRegister });
  Object.assign(element, props);
  document.body.appendChild(element);
  return element;
}

function $(element, id) {
  return element.shadowRoot.querySelector(`[data-id="${id}"]`);
}

function type(element, id, value) {
  const input = $(element, id);
  input.value = value;
  input.dispatchEvent(new CustomEvent("change"));
}

describe("c-evt-register", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    window.history.replaceState({}, "", "/");
    jest.clearAllMocks();
  });

  it("shows the event and the places left", async () => {
    getEvent.mockResolvedValue(EVENT);
    const element = mount({ eventId: EVENT.id });
    await flushPromises();

    expect(getEvent).toHaveBeenCalledWith({ eventId: EVENT.id });
    expect($(element, "event-name").textContent).toBe("Harbour Lights Meetup");
    expect($(element, "spots").textContent).toBe("3 places left");
    expect($(element, "submit")).not.toBeNull();
  });

  it("reads the event from the eventId URL parameter", async () => {
    window.history.replaceState(
      {},
      "",
      "/EvtRegister?eventId=a01XX0000000002AAA"
    );
    getEvent.mockResolvedValue({ ...EVENT, spotsLeft: 1 });
    const element = mount();
    await flushPromises();

    expect(getEvent).toHaveBeenCalledWith({ eventId: "a01XX0000000002AAA" });
    expect($(element, "spots").textContent).toBe("1 place left");
  });

  it("explains when no event is given", async () => {
    const element = mount();
    await flushPromises();
    expect(getEvent).not.toHaveBeenCalled();
    expect($(element, "load-error").textContent).toBe("No event was selected.");
  });

  it("shows the server error when the event cannot be loaded", async () => {
    getEvent.mockRejectedValue({
      body: { message: "This event is not open for registration." }
    });
    const element = mount({ eventId: EVENT.id });
    await flushPromises();
    expect($(element, "load-error").textContent).toBe(
      "This event is not open for registration."
    );
  });

  it("hides the form when the event is full", async () => {
    getEvent.mockResolvedValue({ ...EVENT, spotsLeft: 0, isFull: true });
    const element = mount({ eventId: EVENT.id });
    await flushPromises();
    expect($(element, "full")).not.toBeNull();
    expect($(element, "submit")).toBeNull();
  });

  it("validates the form before calling the server", async () => {
    getEvent.mockResolvedValue(EVENT);
    const element = mount({ eventId: EVENT.id });
    await flushPromises();

    $(element, "submit").click();
    await flushPromises();
    expect($(element, "form-error").textContent).toContain(
      "Please enter your name."
    );

    type(element, "name", "Sam Example");
    type(element, "email", "not-an-email");
    $(element, "submit").click();
    await flushPromises();
    expect($(element, "form-error").textContent).toContain(
      "Please enter a valid email address."
    );
    expect(register).not.toHaveBeenCalled();
  });

  it("registers and shows the ticket", async () => {
    getEvent.mockResolvedValue(EVENT);
    register.mockResolvedValue({
      code: "3F9A-0C21-B7E4-58D0",
      attendeeName: "Sam Example"
    });
    const element = mount({ eventId: EVENT.id });
    await flushPromises();

    type(element, "name", "  Sam Example ");
    type(element, "email", "sam@example.com");
    $(element, "submit").click();
    await flushPromises();

    expect(register).toHaveBeenCalledWith({
      eventId: EVENT.id,
      attendeeName: "Sam Example",
      attendeeEmail: "sam@example.com"
    });
    expect($(element, "success")).not.toBeNull();
    const ticket = element.shadowRoot.querySelector("c-evt-ticket");
    expect(ticket.ticketCode).toBe("3F9A-0C21-B7E4-58D0");
    expect($(element, "submit")).toBeNull();
  });

  it("shows the server error when registration is refused", async () => {
    getEvent.mockResolvedValue(EVENT);
    register.mockRejectedValue({
      body: { message: "Sorry, this event is full." }
    });
    const element = mount({ eventId: EVENT.id });
    await flushPromises();

    type(element, "name", "Sam Example");
    type(element, "email", "sam@example.com");
    $(element, "submit").click();
    await flushPromises();

    expect($(element, "form-error").textContent).toContain(
      "Sorry, this event is full."
    );
    expect($(element, "submit").disabled).toBe(false);
  });
});
