@IsTest
private class EvtTicketEmailServiceTest {
  @TestSetup
  static void setup() {
    insert new evttrackr_Settings__c(
      SetupOwnerId = UserInfo.getOrganizationId(),
      evttrackr_TicketPageUrl__c = 'https://example.invalid/events/EvtTicket',
      evttrackr_RegisterPageUrl__c = 'https://example.invalid/events/EvtRegister'
    );
    evttrackr_EvtTrackrEvent__c evt = new evttrackr_EvtTrackrEvent__c(
      Name = 'Sample Book Club',
      evttrackr_RegistrationOpen__c = true
    );
    insert evt;
    insert new List<evttrackr_EvtTrackrTicket__c>{
      new evttrackr_EvtTrackrTicket__c(
        Name = 'ABCD-0000-0000-0001',
        evttrackr_EvtTrackrEvent__c = evt.Id,
        evttrackr_TicketCode__c = 'ABCD-0000-0000-0001',
        evttrackr_AttendeeName__c = 'Casey Example',
        evttrackr_AttendeeEmail__c = 'casey@example.com'
      ),
      new evttrackr_EvtTrackrTicket__c(
        Name = 'ABCD-0000-0000-0002',
        evttrackr_EvtTrackrEvent__c = evt.Id,
        evttrackr_TicketCode__c = 'ABCD-0000-0000-0002',
        evttrackr_AttendeeName__c = 'No Email Example'
      )
    };
  }

  private static List<EvtTicketEmailService.Request> requests(
    List<evttrackr_EvtTrackrTicket__c> tickets
  ) {
    List<EvtTicketEmailService.Request> reqs = new List<EvtTicketEmailService.Request>();
    for (evttrackr_EvtTrackrTicket__c t : tickets) {
      EvtTicketEmailService.Request req = new EvtTicketEmailService.Request();
      req.ticketId = t.Id;
      reqs.add(req);
    }
    return reqs;
  }

  @IsTest
  static void sendsOneEmailPerTicketWithAddress() {
    List<evttrackr_EvtTrackrTicket__c> tickets = [
      SELECT Id
      FROM evttrackr_EvtTrackrTicket__c
    ];
    Test.startTest();
    EvtTicketEmailService.sendTicketEmails(requests(tickets));
    Test.stopTest();
    Assert.areEqual(1, EvtTicketEmailService.lastAttemptedCount);
  }

  @IsTest
  static void ignoresEmptyRequests() {
    EvtTicketEmailService.sendTicketEmails(
      new List<EvtTicketEmailService.Request>{
        null,
        new EvtTicketEmailService.Request()
      }
    );
    Assert.areEqual(0, EvtTicketEmailService.lastAttemptedCount);
  }

  @IsTest
  static void usesConfiguredSenderSetting() {
    evttrackr_Settings__c settings = evttrackr_Settings__c.getOrgDefaults();
    settings.evttrackr_SenderAddress__c = 'events@example.invalid';
    update settings;
    List<evttrackr_EvtTrackrTicket__c> tickets = [
      SELECT Id
      FROM evttrackr_EvtTrackrTicket__c
      WHERE evttrackr_AttendeeEmail__c != NULL
    ];
    EvtTicketEmailService.sendTicketEmails(requests(tickets));
    Assert.areEqual(1, EvtTicketEmailService.lastAttemptedCount);
  }

  @IsTest
  static void templateRendersTicketDetails() {
    evttrackr_EvtTrackrTicket__c ticket = [
      SELECT Id, evttrackr_TicketUrl__c, evttrackr_EventName__c
      FROM evttrackr_EvtTrackrTicket__c
      WHERE evttrackr_AttendeeEmail__c != NULL
    ];
    Assert.areEqual(
      'https://example.invalid/events/EvtTicket?code=ABCD-0000-0000-0001',
      ticket.evttrackr_TicketUrl__c
    );
    Assert.areEqual('Sample Book Club', ticket.evttrackr_EventName__c);

    Id templateId = [
      SELECT Id
      FROM EmailTemplate
      WHERE DeveloperName = :EvtTicketEmailService.TEMPLATE_NAME
    ]
    .Id;
    Messaging.SingleEmailMessage rendered = Messaging.renderStoredEmailTemplate(
      templateId,
      null,
      ticket.Id
    );
    Assert.isTrue(
      rendered.getSubject().contains('Sample Book Club'),
      rendered.getSubject()
    );
    Assert.isTrue(
      rendered.getPlainTextBody().contains('ABCD-0000-0000-0001'),
      rendered.getPlainTextBody()
    );
    Assert.isTrue(
      rendered.getPlainTextBody().contains(ticket.evttrackr_TicketUrl__c),
      rendered.getPlainTextBody()
    );
  }
}
