/**
 * Endpoints for the public registration and ticket pages, called by the
 * evtRegister and evtTicket components as the site guest user.
 *
 * Runs without sharing because the guest user is given no access to the
 * EvtTrackr objects at all. To keep that safe, every method:
 *  - validates and normalises its input,
 *  - only reads events that have Registration Open ticked,
 *  - only creates tickets (never updates or deletes), and
 *  - returns a small DTO with the fields the public pages display.
 */
public without sharing class EvtRegistrationController {
  public static final String STATUS_REGISTERED = 'Registered';
  public static final String STATUS_CHECKED_IN = 'Checked In';
  public static final String STATUS_CANCELLED = 'Cancelled';

  @TestVisible
  private static final Integer MAX_NAME_LENGTH = 120;
  @TestVisible
  private static final Integer MAX_EMAIL_LENGTH = 254;
  private static final Integer MAX_CODE_ATTEMPTS = 3;
  private static final Pattern EMAIL_PATTERN = Pattern.compile(
    '^[A-Za-z0-9._%+\\-]+@[A-Za-z0-9\\-]+(\\.[A-Za-z0-9\\-]+)*\\.[A-Za-z]{2,}$'
  );

  @TestVisible
  private static final String MSG_EVENT_NOT_FOUND = 'This event is not open for registration.';
  @TestVisible
  private static final String MSG_EVENT_ENDED = 'This event has already ended.';
  @TestVisible
  private static final String MSG_EVENT_FULL = 'Sorry, this event is full.';
  @TestVisible
  private static final String MSG_NAME_REQUIRED = 'Please enter your name.';
  @TestVisible
  private static final String MSG_NAME_TOO_LONG = 'Your name must be 120 characters or fewer.';
  @TestVisible
  private static final String MSG_EMAIL_INVALID = 'Please enter a valid email address.';
  @TestVisible
  private static final String MSG_ALREADY_REGISTERED = 'This email address is already registered for this event.';
  @TestVisible
  private static final String MSG_TICKET_FAILED = 'We could not create your ticket. Please try again.';
  @TestVisible
  private static final String MSG_TICKET_NOT_FOUND = 'Ticket not found.';

  public class EventInfo {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String name;
    @AuraEnabled
    public String description;
    @AuraEnabled
    public Datetime startDateTime;
    @AuraEnabled
    public Datetime endDateTime;
    @AuraEnabled
    public String venue;
    /** Remaining places, or null when the event has no capacity limit. */
    @AuraEnabled
    public Integer spotsLeft;
    @AuraEnabled
    public Boolean isFull;
  }

  public class TicketInfo {
    @AuraEnabled
    public String code;
    @AuraEnabled
    public String attendeeName;
    @AuraEnabled
    public String status;
    @AuraEnabled
    public String eventName;
    @AuraEnabled
    public Datetime startDateTime;
    @AuraEnabled
    public Datetime endDateTime;
    @AuraEnabled
    public String venue;
  }

  /** Public details of an event that is open for registration. */
  @AuraEnabled
  public static EventInfo getEvent(String eventId) {
    Id evtId = parseEventId(eventId);
    List<evttrackr_EvtTrackrEvent__c> events = [
      SELECT
        Id,
        Name,
        evttrackr_Description__c,
        evttrackr_StartDateTime__c,
        evttrackr_EndDateTime__c,
        evttrackr_Venue__c,
        evttrackr_Capacity__c
      FROM evttrackr_EvtTrackrEvent__c
      WHERE Id = :evtId AND evttrackr_RegistrationOpen__c = TRUE
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    if (events.isEmpty()) {
      throw error(MSG_EVENT_NOT_FOUND);
    }
    evttrackr_EvtTrackrEvent__c evt = events[0];

    EventInfo info = new EventInfo();
    info.id = evt.Id;
    info.name = evt.Name;
    info.description = evt.evttrackr_Description__c;
    info.startDateTime = evt.evttrackr_StartDateTime__c;
    info.endDateTime = evt.evttrackr_EndDateTime__c;
    info.venue = evt.evttrackr_Venue__c;
    if (evt.evttrackr_Capacity__c == null) {
      info.isFull = false;
    } else {
      info.spotsLeft = Math.max(
        0,
        evt.evttrackr_Capacity__c.intValue() - countActiveTickets(evt.Id)
      );
      info.isFull = info.spotsLeft == 0;
    }
    return info;
  }

  /**
   * Registers an attendee and returns their ticket. The ticket email is
   * sent afterwards by the EvtTrackr_Send_Ticket_Email flow.
   */
  @AuraEnabled
  public static TicketInfo register(
    String eventId,
    String attendeeName,
    String attendeeEmail
  ) {
    Id evtId = parseEventId(eventId);
    String name = attendeeName == null ? '' : attendeeName.normalizeSpace();
    String email = attendeeEmail == null
      ? ''
      : attendeeEmail.trim().toLowerCase();

    if (String.isBlank(name)) {
      throw error(MSG_NAME_REQUIRED);
    }
    if (name.length() > MAX_NAME_LENGTH) {
      throw error(MSG_NAME_TOO_LONG);
    }
    if (
      String.isBlank(email) ||
      email.length() > MAX_EMAIL_LENGTH ||
      !EMAIL_PATTERN.matcher(email).matches()
    ) {
      throw error(MSG_EMAIL_INVALID);
    }

    // Lock the event row so parallel registrations cannot overshoot capacity.
    List<evttrackr_EvtTrackrEvent__c> events = [
      SELECT
        Id,
        Name,
        evttrackr_StartDateTime__c,
        evttrackr_EndDateTime__c,
        evttrackr_Venue__c,
        evttrackr_Capacity__c
      FROM evttrackr_EvtTrackrEvent__c
      WHERE Id = :evtId AND evttrackr_RegistrationOpen__c = TRUE
      WITH SYSTEM_MODE
      LIMIT 1
      FOR UPDATE
    ];
    if (events.isEmpty()) {
      throw error(MSG_EVENT_NOT_FOUND);
    }
    evttrackr_EvtTrackrEvent__c evt = events[0];

    if (
      evt.evttrackr_EndDateTime__c != null &&
      evt.evttrackr_EndDateTime__c < Datetime.now()
    ) {
      throw error(MSG_EVENT_ENDED);
    }

    Integer sameEmail = [
      SELECT COUNT()
      FROM evttrackr_EvtTrackrTicket__c
      WHERE
        evttrackr_EvtTrackrEvent__c = :evtId
        AND evttrackr_AttendeeEmail__c = :email
        AND evttrackr_Status__c != :STATUS_CANCELLED
      WITH SYSTEM_MODE
    ];
    if (sameEmail > 0) {
      throw error(MSG_ALREADY_REGISTERED);
    }

    if (
      evt.evttrackr_Capacity__c != null &&
      countActiveTickets(evtId) >= evt.evttrackr_Capacity__c.intValue()
    ) {
      throw error(MSG_EVENT_FULL);
    }

    evttrackr_EvtTrackrTicket__c ticket = new evttrackr_EvtTrackrTicket__c(
      evttrackr_EvtTrackrEvent__c = evtId,
      evttrackr_AttendeeName__c = name,
      evttrackr_AttendeeEmail__c = email,
      evttrackr_Status__c = STATUS_REGISTERED
    );
    insertWithUniqueCode(ticket);

    TicketInfo info = new TicketInfo();
    info.code = ticket.evttrackr_TicketCode__c;
    info.attendeeName = name;
    info.status = STATUS_REGISTERED;
    info.eventName = evt.Name;
    info.startDateTime = evt.evttrackr_StartDateTime__c;
    info.endDateTime = evt.evttrackr_EndDateTime__c;
    info.venue = evt.evttrackr_Venue__c;
    return info;
  }

  /** Public view of a ticket, looked up by its secret code. */
  @AuraEnabled
  public static TicketInfo getTicket(String code) {
    String normalized = EvtTicketCodes.normalize(code);
    if (normalized == null) {
      throw error(MSG_TICKET_NOT_FOUND);
    }
    List<evttrackr_EvtTrackrTicket__c> tickets = [
      SELECT
        evttrackr_TicketCode__c,
        evttrackr_AttendeeName__c,
        evttrackr_Status__c,
        evttrackr_EvtTrackrEvent__r.Name,
        evttrackr_EvtTrackrEvent__r.evttrackr_StartDateTime__c,
        evttrackr_EvtTrackrEvent__r.evttrackr_EndDateTime__c,
        evttrackr_EvtTrackrEvent__r.evttrackr_Venue__c
      FROM evttrackr_EvtTrackrTicket__c
      WHERE evttrackr_TicketCode__c = :normalized
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    if (tickets.isEmpty()) {
      throw error(MSG_TICKET_NOT_FOUND);
    }
    evttrackr_EvtTrackrTicket__c ticket = tickets[0];

    TicketInfo info = new TicketInfo();
    info.code = ticket.evttrackr_TicketCode__c;
    info.attendeeName = ticket.evttrackr_AttendeeName__c;
    info.status = ticket.evttrackr_Status__c;
    info.eventName = ticket.evttrackr_EvtTrackrEvent__r.Name;
    info.startDateTime = ticket.evttrackr_EvtTrackrEvent__r.evttrackr_StartDateTime__c;
    info.endDateTime = ticket.evttrackr_EvtTrackrEvent__r.evttrackr_EndDateTime__c;
    info.venue = ticket.evttrackr_EvtTrackrEvent__r.evttrackr_Venue__c;
    return info;
  }

  private static void insertWithUniqueCode(
    evttrackr_EvtTrackrTicket__c ticket
  ) {
    for (Integer attempt = 0; attempt < MAX_CODE_ATTEMPTS; attempt++) {
      String code = EvtTicketCodes.generate();
      ticket.evttrackr_TicketCode__c = code;
      ticket.Name = code;
      Database.SaveResult result = Database.insert(
        ticket,
        false,
        AccessLevel.SYSTEM_MODE
      );
      if (result.isSuccess()) {
        return;
      }
      if (!isDuplicateValue(result)) {
        break;
      }
    }
    throw error(MSG_TICKET_FAILED);
  }

  private static Boolean isDuplicateValue(Database.SaveResult result) {
    for (Database.Error err : result.getErrors()) {
      if (err.getStatusCode() == StatusCode.DUPLICATE_VALUE) {
        return true;
      }
    }
    return false;
  }

  private static Integer countActiveTickets(Id evtId) {
    return [
      SELECT COUNT()
      FROM evttrackr_EvtTrackrTicket__c
      WHERE
        evttrackr_EvtTrackrEvent__c = :evtId
        AND evttrackr_Status__c != :STATUS_CANCELLED
      WITH SYSTEM_MODE
    ];
  }

  private static Id parseEventId(String eventId) {
    if (String.isBlank(eventId)) {
      throw error(MSG_EVENT_NOT_FOUND);
    }
    Id parsed;
    try {
      parsed = Id.valueOf(eventId.trim());
    } catch (Exception e) {
      throw error(MSG_EVENT_NOT_FOUND);
    }
    if (parsed.getSobjectType() != evttrackr_EvtTrackrEvent__c.SObjectType) {
      throw error(MSG_EVENT_NOT_FOUND);
    }
    return parsed;
  }

  private static AuraHandledException error(String message) {
    AuraHandledException e = new AuraHandledException(message);
    e.setMessage(message);
    return e;
  }
}
