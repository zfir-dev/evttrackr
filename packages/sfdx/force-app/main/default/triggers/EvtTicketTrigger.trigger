/**
 * Gives tickets created inside Salesforce (for example from the New button
 * or a data import) a ticket code and the Registered status, so they get a
 * QR code and the ticket email like public registrations do.
 */
trigger EvtTicketTrigger on evttrackr_EvtTrackrTicket__c(before insert) {
  for (evttrackr_EvtTrackrTicket__c ticket : Trigger.new) {
    if (String.isBlank(ticket.evttrackr_TicketCode__c)) {
      ticket.evttrackr_TicketCode__c = EvtTicketCodes.generate();
    }
    if (String.isBlank(ticket.evttrackr_Status__c)) {
      ticket.evttrackr_Status__c = EvtRegistrationController.STATUS_REGISTERED;
    }
  }
}
