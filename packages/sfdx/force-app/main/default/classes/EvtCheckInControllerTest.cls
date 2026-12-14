@IsTest
private class EvtCheckInControllerTest {
  private static final String REGISTERED = '1111-2222-3333-4444';
  private static final String CHECKED_IN = '5555-6666-7777-8888';
  private static final String CANCELLED = '9999-AAAA-BBBB-CCCC';

  @TestSetup
  static void setup() {
    evttrackr_EvtTrackrEvent__c evt = new evttrackr_EvtTrackrEvent__c(
      Name = 'Sample Product Launch',
      evttrackr_RegistrationOpen__c = true,
      evttrackr_StartDateTime__c = Datetime.now().addDays(1)
    );
    insert evt;
    insert new List<evttrackr_EvtTrackrTicket__c>{
      ticket(evt.Id, REGISTERED, 'Registered', null),
      ticket(evt.Id, CHECKED_IN, 'Checked In', Datetime.now().addMinutes(-10)),
      ticket(evt.Id, CANCELLED, 'Cancelled', null)
    };

    System.runAs(new User(Id = UserInfo.getUserId())) {
      User staff = newUser('evt.staff');
      User outsider = newUser('evt.outsider');
      insert new List<User>{ staff, outsider };
      PermissionSet admin = [
        SELECT Id
        FROM PermissionSet
        WHERE Name = 'EvtTrackr_Admin'
        LIMIT 1
      ];
      insert new PermissionSetAssignment(
        AssigneeId = staff.Id,
        PermissionSetId = admin.Id
      );
    }
  }

  private static evttrackr_EvtTrackrTicket__c ticket(
    Id evtId,
    String code,
    String status,
    Datetime checkedInAt
  ) {
    return new evttrackr_EvtTrackrTicket__c(
      Name = code,
      evttrackr_EvtTrackrEvent__c = evtId,
      evttrackr_TicketCode__c = code,
      evttrackr_AttendeeName__c = 'Attendee ' + code.left(4),
      evttrackr_AttendeeEmail__c = code.left(4).toLowerCase() + '@example.com',
      evttrackr_Status__c = status,
      evttrackr_CheckedInAt__c = checkedInAt
    );
  }

  private static User newUser(String alias) {
    Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
    String unique =
      alias +
      '.' +
      EncodingUtil.convertToHex(Crypto.generateAesKey(128)).left(8);
    return new User(
      Alias = alias.right(8),
      Email = alias + '@example.com',
      EmailEncodingKey = 'UTF-8',
      LastName = 'Example',
      LanguageLocaleKey = 'en_US',
      LocaleSidKey = 'en_US',
      ProfileId = p.Id,
      TimeZoneSidKey = 'Indian/Mauritius',
      Username = unique + '@example.com.invalid'
    );
  }

  private static User staff() {
    return [SELECT Id FROM User WHERE Email = 'evt.staff@example.com' LIMIT 1];
  }

  @IsTest
  static void checksInRegisteredTicket() {
    EvtCheckInController.CheckInResult result;
    System.runAs(staff()) {
      result = EvtCheckInController.checkIn(REGISTERED.toLowerCase());
    }
    Assert.isTrue(result.success);
    Assert.areEqual(EvtCheckInController.MSG_CHECKED_IN, result.message);
    Assert.areEqual(REGISTERED, result.code);
    Assert.areEqual('Sample Product Launch', result.eventName);

    evttrackr_EvtTrackrTicket__c saved = [
      SELECT evttrackr_Status__c, evttrackr_CheckedInAt__c
      FROM evttrackr_EvtTrackrTicket__c
      WHERE evttrackr_TicketCode__c = :REGISTERED
    ];
    Assert.areEqual('Checked In', saved.evttrackr_Status__c);
    Assert.isNotNull(saved.evttrackr_CheckedInAt__c);
  }

  @IsTest
  static void refusesDuplicateCheckIn() {
    EvtCheckInController.CheckInResult first;
    EvtCheckInController.CheckInResult second;
    System.runAs(staff()) {
      first = EvtCheckInController.checkIn(CHECKED_IN);
      Assert.isTrue(EvtCheckInController.checkIn(REGISTERED).success);
      second = EvtCheckInController.checkIn(REGISTERED);
    }
    Assert.isFalse(first.success);
    Assert.areEqual(EvtCheckInController.MSG_ALREADY, first.message);
    Assert.isNotNull(first.checkedInAt);
    Assert.isFalse(second.success);
    Assert.areEqual(EvtCheckInController.MSG_ALREADY, second.message);
  }

  @IsTest
  static void refusesCancelledUnknownAndInvalidCodes() {
    System.runAs(staff()) {
      EvtCheckInController.CheckInResult cancelled = EvtCheckInController.checkIn(
        CANCELLED
      );
      Assert.isFalse(cancelled.success);
      Assert.areEqual(EvtCheckInController.MSG_CANCELLED, cancelled.message);

      EvtCheckInController.CheckInResult unknown = EvtCheckInController.checkIn(
        '0000-0000-0000-0000'
      );
      Assert.isFalse(unknown.success);
      Assert.areEqual(EvtCheckInController.MSG_NOT_FOUND, unknown.message);

      for (String bad : new List<String>{ null, '', 'hello' }) {
        EvtCheckInController.CheckInResult invalid = EvtCheckInController.checkIn(
          bad
        );
        Assert.isFalse(invalid.success);
        Assert.areEqual(EvtCheckInController.MSG_INVALID_CODE, invalid.message);
      }
    }
    Assert.areEqual(
      'Cancelled',
      [
        SELECT evttrackr_Status__c
        FROM evttrackr_EvtTrackrTicket__c
        WHERE evttrackr_TicketCode__c = :CANCELLED
      ]
      .evttrackr_Status__c
    );
  }

  @IsTest
  static void refusesUsersWithoutTicketAccess() {
    User outsider = [
      SELECT Id
      FROM User
      WHERE Email = 'evt.outsider@example.com'
      LIMIT 1
    ];
    Boolean refused = false;
    System.runAs(outsider) {
      try {
        EvtCheckInController.checkIn(REGISTERED);
      } catch (AuraHandledException e) {
        refused = e.getMessage() == EvtCheckInController.MSG_NO_ACCESS;
      }
    }
    Assert.isTrue(
      refused,
      'A user without the EvtTrackr Admin permission set must not check in'
    );
    Assert.areEqual(
      'Registered',
      [
        SELECT evttrackr_Status__c
        FROM evttrackr_EvtTrackrTicket__c
        WHERE evttrackr_TicketCode__c = :REGISTERED
      ]
      .evttrackr_Status__c
    );
  }
}
