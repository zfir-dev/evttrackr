@IsTest
private class EvtRegistrationControllerTest {
  private static final String OPEN_EVENT = 'Harbour Lights Meetup';
  private static final String CLOSED_EVENT = 'Closed Planning Session';
  private static final String SMALL_EVENT = 'Tiny Workshop';
  private static final String UNLIMITED_EVENT = 'Open Air Concert';
  private static final String ENDED_EVENT = 'Last Year Gala';

  @TestSetup
  static void setup() {
    Datetime nextWeek = Datetime.now().addDays(7);
    insert new List<evttrackr_EvtTrackrEvent__c>{
      event(OPEN_EVENT, true, 2, nextWeek),
      event(CLOSED_EVENT, false, 10, nextWeek),
      event(SMALL_EVENT, true, 1, nextWeek),
      event(UNLIMITED_EVENT, true, null, nextWeek),
      event(ENDED_EVENT, true, 10, Datetime.now().addDays(-3))
    };
  }

  private static evttrackr_EvtTrackrEvent__c event(
    String name,
    Boolean open,
    Integer capacity,
    Datetime startAt
  ) {
    return new evttrackr_EvtTrackrEvent__c(
      Name = name,
      evttrackr_RegistrationOpen__c = open,
      evttrackr_Capacity__c = capacity,
      evttrackr_StartDateTime__c = startAt,
      evttrackr_EndDateTime__c = startAt.addHours(2),
      evttrackr_Venue__c = 'Example Hall, 1 Sample Street',
      evttrackr_Description__c = 'A made-up event for tests.'
    );
  }

  private static Id eventId(String name) {
    return [
      SELECT Id
      FROM evttrackr_EvtTrackrEvent__c
      WHERE Name = :name
      LIMIT 1
    ]
    .Id;
  }

  private static String registerExpectingError(
    String evtId,
    String name,
    String email
  ) {
    try {
      EvtRegistrationController.register(evtId, name, email);
    } catch (AuraHandledException e) {
      return e.getMessage();
    }
    Assert.fail('Expected registration to be refused');
    return null;
  }

  @IsTest
  static void getEventReturnsPublicDetails() {
    EvtRegistrationController.EventInfo info = EvtRegistrationController.getEvent(
      eventId(OPEN_EVENT)
    );
    Assert.areEqual(OPEN_EVENT, info.name);
    Assert.areEqual('Example Hall, 1 Sample Street', info.venue);
    Assert.areEqual(2, info.spotsLeft);
    Assert.isFalse(info.isFull);
    Assert.isNotNull(info.startDateTime);
  }

  @IsTest
  static void getEventWithoutCapacityHasNoLimit() {
    EvtRegistrationController.EventInfo info = EvtRegistrationController.getEvent(
      eventId(UNLIMITED_EVENT)
    );
    Assert.isNull(info.spotsLeft);
    Assert.isFalse(info.isFull);
  }

  @IsTest
  static void getEventRefusesClosedAndInvalidIds() {
    List<String> badIds = new List<String>{
      eventId(CLOSED_EVENT),
      null,
      '   ',
      'not-an-id',
      UserInfo.getUserId()
    };
    for (String badId : badIds) {
      try {
        EvtRegistrationController.getEvent(badId);
        Assert.fail('Expected an error for ' + badId);
      } catch (AuraHandledException e) {
        Assert.areEqual(
          EvtRegistrationController.MSG_EVENT_NOT_FOUND,
          e.getMessage()
        );
      }
    }
  }

  @IsTest
  static void registerCreatesTicket() {
    Test.startTest();
    EvtRegistrationController.TicketInfo info = EvtRegistrationController.register(
      eventId(OPEN_EVENT),
      '  Alex   Sample ',
      ' Alex.Sample@Example.com '
    );
    Test.stopTest();

    Assert.isTrue(
      Pattern.matches('[0-9A-F]{4}(-[0-9A-F]{4}){3}', info.code),
      info.code
    );
    Assert.areEqual('Alex Sample', info.attendeeName);
    Assert.areEqual(OPEN_EVENT, info.eventName);
    Assert.areEqual(EvtRegistrationController.STATUS_REGISTERED, info.status);

    evttrackr_EvtTrackrTicket__c ticket = [
      SELECT
        Name,
        evttrackr_AttendeeEmail__c,
        evttrackr_Status__c,
        evttrackr_EvtTrackrEvent__c
      FROM evttrackr_EvtTrackrTicket__c
      WHERE evttrackr_TicketCode__c = :info.code
    ];
    Assert.areEqual(
      'alex.sample@example.com',
      ticket.evttrackr_AttendeeEmail__c
    );
    Assert.areEqual(info.code, ticket.Name);
    Assert.areEqual(eventId(OPEN_EVENT), ticket.evttrackr_EvtTrackrEvent__c);
    Assert.areEqual(
      1,
      EvtRegistrationController.getEvent(eventId(OPEN_EVENT)).spotsLeft
    );
  }

  @IsTest
  static void registerValidatesInput() {
    String evtId = eventId(OPEN_EVENT);
    Assert.areEqual(
      EvtRegistrationController.MSG_NAME_REQUIRED,
      registerExpectingError(evtId, '  ', 'a@example.com')
    );
    Assert.areEqual(
      EvtRegistrationController.MSG_NAME_REQUIRED,
      registerExpectingError(evtId, null, 'a@example.com')
    );
    Assert.areEqual(
      EvtRegistrationController.MSG_NAME_TOO_LONG,
      registerExpectingError(
        evtId,
        'x'.repeat(EvtRegistrationController.MAX_NAME_LENGTH + 1),
        'a@example.com'
      )
    );
    for (
      String badEmail : new List<String>{
        null,
        '',
        'no-at-sign',
        'a@b',
        'a b@example.com',
        'a@example.c'
      }
    ) {
      Assert.areEqual(
        EvtRegistrationController.MSG_EMAIL_INVALID,
        registerExpectingError(evtId, 'Sam Example', badEmail)
      );
    }
    Assert.areEqual(
      EvtRegistrationController.MSG_EMAIL_INVALID,
      registerExpectingError(
        evtId,
        'Sam Example',
        'x'.repeat(250) + '@example.com'
      )
    );
    Assert.areEqual(
      EvtRegistrationController.MSG_EVENT_NOT_FOUND,
      registerExpectingError(
        eventId(CLOSED_EVENT),
        'Sam Example',
        'sam@example.com'
      )
    );
    Assert.areEqual(0, [SELECT COUNT() FROM evttrackr_EvtTrackrTicket__c]);
  }

  @IsTest
  static void registerRefusesEndedEvent() {
    Assert.areEqual(
      EvtRegistrationController.MSG_EVENT_ENDED,
      registerExpectingError(
        eventId(ENDED_EVENT),
        'Sam Example',
        'sam@example.com'
      )
    );
  }

  @IsTest
  static void registerRefusesDuplicateEmail() {
    String evtId = eventId(OPEN_EVENT);
    EvtRegistrationController.register(
      evtId,
      'Robin Example',
      'robin@example.com'
    );
    Assert.areEqual(
      EvtRegistrationController.MSG_ALREADY_REGISTERED,
      registerExpectingError(evtId, 'Robin Again', 'ROBIN@example.com')
    );
  }

  @IsTest
  static void registerEnforcesCapacityAndCancellationFreesSpot() {
    String evtId = eventId(SMALL_EVENT);
    EvtRegistrationController.TicketInfo first = EvtRegistrationController.register(
      evtId,
      'Kim Example',
      'kim@example.com'
    );
    Assert.isTrue(EvtRegistrationController.getEvent(evtId).isFull);
    Assert.areEqual(
      EvtRegistrationController.MSG_EVENT_FULL,
      registerExpectingError(evtId, 'Lee Example', 'lee@example.com')
    );

    evttrackr_EvtTrackrTicket__c ticket = [
      SELECT Id
      FROM evttrackr_EvtTrackrTicket__c
      WHERE evttrackr_TicketCode__c = :first.code
    ];
    ticket.evttrackr_Status__c = EvtRegistrationController.STATUS_CANCELLED;
    update ticket;

    EvtRegistrationController.TicketInfo second = EvtRegistrationController.register(
      evtId,
      'Lee Example',
      'lee@example.com'
    );
    Assert.areNotEqual(first.code, second.code);
  }

  @IsTest
  static void registerRetriesWhenCodeIsTaken() {
    String evtId = eventId(UNLIMITED_EVENT);
    insert new evttrackr_EvtTrackrTicket__c(
      Name = 'AAAA-AAAA-AAAA-AAAA',
      evttrackr_EvtTrackrEvent__c = evtId,
      evttrackr_TicketCode__c = 'AAAA-AAAA-AAAA-AAAA',
      evttrackr_Status__c = EvtRegistrationController.STATUS_REGISTERED
    );
    EvtTicketCodes.forcedCodes = new List<String>{
      'AAAA-AAAA-AAAA-AAAA',
      'BBBB-BBBB-BBBB-BBBB'
    };
    EvtRegistrationController.TicketInfo info = EvtRegistrationController.register(
      evtId,
      'Pat Example',
      'pat@example.com'
    );
    Assert.areEqual('BBBB-BBBB-BBBB-BBBB', info.code);
  }

  @IsTest
  static void registerGivesUpAfterRepeatedCollisions() {
    String evtId = eventId(UNLIMITED_EVENT);
    insert new evttrackr_EvtTrackrTicket__c(
      Name = 'AAAA-AAAA-AAAA-AAAA',
      evttrackr_EvtTrackrEvent__c = evtId,
      evttrackr_TicketCode__c = 'AAAA-AAAA-AAAA-AAAA'
    );
    EvtTicketCodes.forcedCodes = new List<String>{
      'AAAA-AAAA-AAAA-AAAA',
      'AAAA-AAAA-AAAA-AAAA',
      'AAAA-AAAA-AAAA-AAAA'
    };
    Assert.areEqual(
      EvtRegistrationController.MSG_TICKET_FAILED,
      registerExpectingError(evtId, 'Pat Example', 'pat@example.com')
    );
  }

  @IsTest
  static void getTicketByCode() {
    EvtRegistrationController.TicketInfo created = EvtRegistrationController.register(
      eventId(OPEN_EVENT),
      'Jo Example',
      'jo@example.com'
    );
    EvtRegistrationController.TicketInfo found = EvtRegistrationController.getTicket(
      created.code.toLowerCase().replace('-', ' ')
    );
    Assert.areEqual(created.code, found.code);
    Assert.areEqual('Jo Example', found.attendeeName);
    Assert.areEqual(OPEN_EVENT, found.eventName);
    Assert.areEqual('Example Hall, 1 Sample Street', found.venue);
    Assert.areEqual(EvtRegistrationController.STATUS_REGISTERED, found.status);
  }

  @IsTest
  static void getTicketRefusesUnknownCodes() {
    for (
      String code : new List<String>{ null, '', 'nope', '0000-0000-0000-0000' }
    ) {
      try {
        EvtRegistrationController.getTicket(code);
        Assert.fail('Expected an error for ' + code);
      } catch (AuraHandledException e) {
        Assert.areEqual(
          EvtRegistrationController.MSG_TICKET_NOT_FOUND,
          e.getMessage()
        );
      }
    }
  }
}
