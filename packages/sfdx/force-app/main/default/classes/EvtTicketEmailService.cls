/**
 * Sends attendees their ticket email using the EvtTrackr_Ticket email
 * template. Called by the EvtTrackr_Send_Ticket_Email record-triggered flow
 * on its asynchronous path, which runs as the Automated Process user.
 *
 * Salesforce requires an organization-wide sender for email from the
 * Automated Process user, so the sender is the address in EvtTrackr Settings
 * (Sender Address), or else the org's default no-reply address.
 */
public without sharing class EvtTicketEmailService {
  @TestVisible
  private static final String TEMPLATE_NAME = 'EvtTrackr_Ticket';

  /** Number of emails handed to Messaging.sendEmail in the last call. */
  @TestVisible
  private static Integer lastAttemptedCount = 0;

  public class Request {
    @InvocableVariable(label='Ticket ID' required=true)
    public Id ticketId;
  }

  @InvocableMethod(
    label='Send EvtTrackr Ticket Email'
    description='Emails each attendee their ticket code and a link to their QR code.'
    category='EvtTrackr'
  )
  public static void sendTicketEmails(List<Request> requests) {
    lastAttemptedCount = 0;
    Set<Id> ticketIds = new Set<Id>();
    for (Request req : requests) {
      if (req != null && req.ticketId != null) {
        ticketIds.add(req.ticketId);
      }
    }
    if (ticketIds.isEmpty()) {
      return;
    }

    List<EmailTemplate> templates = [
      SELECT Id
      FROM EmailTemplate
      WHERE DeveloperName = :TEMPLATE_NAME
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    if (templates.isEmpty()) {
      System.debug(
        LoggingLevel.ERROR,
        'EvtTrackr: email template ' + TEMPLATE_NAME + ' not found'
      );
      return;
    }
    Id senderId = findSenderId();

    List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
    for (evttrackr_EvtTrackrTicket__c ticket : [
      SELECT Id, evttrackr_AttendeeEmail__c
      FROM evttrackr_EvtTrackrTicket__c
      WHERE
        Id IN :ticketIds
        AND evttrackr_AttendeeEmail__c != NULL
        AND evttrackr_TicketCode__c != NULL
      WITH SYSTEM_MODE
    ]) {
      Messaging.SingleEmailMessage rendered = Messaging.renderStoredEmailTemplate(
        templates[0].Id,
        null,
        ticket.Id
      );
      Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
      email.setToAddresses(
        new List<String>{ ticket.evttrackr_AttendeeEmail__c }
      );
      email.setSubject(rendered.getSubject());
      email.setPlainTextBody(rendered.getPlainTextBody());
      if (String.isNotBlank(rendered.getHtmlBody())) {
        email.setHtmlBody(rendered.getHtmlBody());
      }
      email.setSaveAsActivity(false);
      if (senderId != null) {
        email.setOrgWideEmailAddressId(senderId);
      }
      emails.add(email);
    }
    if (emails.isEmpty()) {
      return;
    }

    lastAttemptedCount = emails.size();
    try {
      for (
        Messaging.SendEmailResult result : Messaging.sendEmail(emails, false)
      ) {
        if (!result.isSuccess()) {
          System.debug(
            LoggingLevel.ERROR,
            'EvtTrackr: ticket email failed: ' + result.getErrors()
          );
        }
      }
    } catch (EmailException e) {
      // For example when email deliverability is switched off in the org.
      System.debug(
        LoggingLevel.ERROR,
        'EvtTrackr: ticket emails not sent: ' + e.getMessage()
      );
    }
  }

  private static Id findSenderId() {
    evttrackr_Settings__c settings = evttrackr_Settings__c.getOrgDefaults();
    String address = settings == null
      ? null
      : settings.evttrackr_SenderAddress__c;
    List<OrgWideEmailAddress> senders;
    if (String.isNotBlank(address)) {
      senders = [
        SELECT Id
        FROM OrgWideEmailAddress
        WHERE Address = :address
        WITH SYSTEM_MODE
        LIMIT 1
      ];
    } else {
      senders = [
        SELECT Id
        FROM OrgWideEmailAddress
        WHERE Purpose IN ('DefaultNoreply', 'UserSelectionAndDefaultNoreply')
        WITH SYSTEM_MODE
        LIMIT 1
      ];
    }
    return senders.isEmpty() ? null : senders[0].Id;
  }
}
