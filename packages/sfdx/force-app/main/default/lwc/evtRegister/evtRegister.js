import { LightningElement, api } from "lwc";
import getEvent from "@salesforce/apex/EvtRegistrationController.getEvent";
import register from "@salesforce/apex/EvtRegistrationController.register";
import { reduceError, readQueryParam, isValidEmail } from "c/evtUtils";

/**
 * Public registration form for one event. The event comes from the
 * event-id property, or else from the eventId query string parameter.
 */
export default class EvtRegister extends LightningElement {
  @api eventId;

  event;
  loadError;
  formError;
  loading = true;
  submitting = false;
  ticketCode;
  attendeeName = "";
  attendeeEmail = "";

  connectedCallback() {
    this.loadEvent();
  }

  get resolvedEventId() {
    return this.eventId || readQueryParam("eventId");
  }

  async loadEvent() {
    const eventId = this.resolvedEventId;
    if (!eventId) {
      this.loadError = "No event was selected.";
      this.loading = false;
      return;
    }
    try {
      this.event = await getEvent({ eventId });
    } catch (error) {
      this.loadError = reduceError(error);
    } finally {
      this.loading = false;
    }
  }

  get hasSpotsLeft() {
    return (
      this.event &&
      this.event.spotsLeft !== null &&
      this.event.spotsLeft !== undefined
    );
  }

  get spotsLabel() {
    const n = this.event.spotsLeft;
    return n === 1 ? "1 place left" : `${n} places left`;
  }

  handleNameChange(evt) {
    this.attendeeName = evt.target.value;
  }

  handleEmailChange(evt) {
    this.attendeeEmail = evt.target.value;
  }

  async handleRegister() {
    this.formError = undefined;
    const name = (this.attendeeName || "").trim();
    const email = (this.attendeeEmail || "").trim();
    if (!name) {
      this.formError = "Please enter your name.";
      return;
    }
    if (!isValidEmail(email)) {
      this.formError = "Please enter a valid email address.";
      return;
    }
    this.submitting = true;
    try {
      const ticket = await register({
        eventId: this.event.id,
        attendeeName: name,
        attendeeEmail: email
      });
      this.ticketCode = ticket.code;
    } catch (error) {
      this.formError = reduceError(error);
    } finally {
      this.submitting = false;
    }
  }
}
