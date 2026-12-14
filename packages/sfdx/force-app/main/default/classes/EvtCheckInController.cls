/**
 * Door check-in for staff, used by the evtCheckIn component in the
 * Salesforce mobile app. Runs with sharing and in user mode, so only users
 * with edit access to tickets (for example through the EvtTrackr Admin
 * permission set) can check people in.
 */
public with sharing class EvtCheckInController {
  @TestVisible
  private static final String MSG_INVALID_CODE = 'Enter or scan a valid ticket code.';
  @TestVisible
  private static final String MSG_NOT_FOUND = 'No ticket found for this code.';
  @TestVisible
  private static final String MSG_CANCELLED = 'This ticket was cancelled.';
  @TestVisible
  private static final String MSG_ALREADY = 'Already checked in.';
  @TestVisible
  private static final String MSG_CHECKED_IN = 'Checked in.';
  @TestVisible
  private static final String MSG_NO_ACCESS = 'You do not have permission to check in tickets.';

  public class CheckInResult {
    @AuraEnabled
    public Boolean success = false;
    @AuraEnabled
    public String message;
    @AuraEnabled
    public String code;
    @AuraEnabled
    public String attendeeName;
    @AuraEnabled
    public String eventName;
    @AuraEnabled
    public String status;
    @AuraEnabled
    public Datetime checkedInAt;
  }

  @AuraEnabled
  public static CheckInResult checkIn(String code) {
    CheckInResult result = new CheckInResult();
    String normalized = EvtTicketCodes.normalize(code);
    if (normalized == null) {
      result.message = MSG_INVALID_CODE;
      return result;
    }

    List<evttrackr_EvtTrackrTicket__c> tickets;
    try {
      tickets = [
        SELECT
          Id,
          evttrackr_TicketCode__c,
          evttrackr_AttendeeName__c,
          evttrackr_EventName__c,
          evttrackr_Status__c,
          evttrackr_CheckedInAt__c
        FROM evttrackr_EvtTrackrTicket__c
        WHERE evttrackr_TicketCode__c = :normalized
        WITH USER_MODE
        LIMIT 1
        FOR UPDATE
      ];
    } catch (QueryException e) {
      throw error(MSG_NO_ACCESS);
    }

    if (tickets.isEmpty()) {
      result.code = normalized;
      result.message = MSG_NOT_FOUND;
      return result;
    }

    evttrackr_EvtTrackrTicket__c ticket = tickets[0];
    result.code = ticket.evttrackr_TicketCode__c;
    result.attendeeName = ticket.evttrackr_AttendeeName__c;
    result.eventName = ticket.evttrackr_EventName__c;
    result.status = ticket.evttrackr_Status__c;
    result.checkedInAt = ticket.evttrackr_CheckedInAt__c;

    if (
      ticket.evttrackr_Status__c == EvtRegistrationController.STATUS_CHECKED_IN
    ) {
      result.message = MSG_ALREADY;
      return result;
    }
    if (
      ticket.evttrackr_Status__c == EvtRegistrationController.STATUS_CANCELLED
    ) {
      result.message = MSG_CANCELLED;
      return result;
    }

    ticket.evttrackr_Status__c = EvtRegistrationController.STATUS_CHECKED_IN;
    ticket.evttrackr_CheckedInAt__c = Datetime.now();
    try {
      Database.update(ticket, AccessLevel.USER_MODE);
    } catch (DmlException e) {
      throw error(MSG_NO_ACCESS);
    }

    result.success = true;
    result.message = MSG_CHECKED_IN;
    result.status = ticket.evttrackr_Status__c;
    result.checkedInAt = ticket.evttrackr_CheckedInAt__c;
    return result;
  }

  private static AuraHandledException error(String message) {
    AuraHandledException e = new AuraHandledException(message);
    e.setMessage(message);
    return e;
  }
}
