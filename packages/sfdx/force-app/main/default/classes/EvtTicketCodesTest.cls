@IsTest
private class EvtTicketCodesTest {
  @IsTest
  static void generatesFormattedUniqueCodes() {
    Set<String> seen = new Set<String>();
    for (Integer i = 0; i < 50; i++) {
      String code = EvtTicketCodes.generate();
      Assert.isTrue(
        Pattern.matches('[0-9A-F]{4}(-[0-9A-F]{4}){3}', code),
        'Unexpected format: ' + code
      );
      seen.add(code);
    }
    Assert.areEqual(50, seen.size(), 'Codes should not repeat');
  }

  @IsTest
  static void usesForcedCodesFirst() {
    EvtTicketCodes.forcedCodes = new List<String>{ 'AAAA-AAAA-AAAA-AAAA' };
    Assert.areEqual('AAAA-AAAA-AAAA-AAAA', EvtTicketCodes.generate());
    Assert.areNotEqual('AAAA-AAAA-AAAA-AAAA', EvtTicketCodes.generate());
  }

  @IsTest
  static void normalizesHumanInput() {
    Assert.areEqual(
      '3F9A-0C21-B7E4-58D0',
      EvtTicketCodes.normalize(' 3f9a 0c21-b7e4 58d0 ')
    );
    Assert.areEqual(
      '3F9A-0C21-B7E4-58D0',
      EvtTicketCodes.normalize('3F9A0C21B7E458D0')
    );
    Assert.isNull(EvtTicketCodes.normalize(null));
    Assert.isNull(EvtTicketCodes.normalize('   '));
    Assert.isNull(EvtTicketCodes.normalize('3F9A-0C21-B7E4'));
    Assert.isNull(EvtTicketCodes.normalize('ZZZZ-0C21-B7E4-58D0'));
    Assert.isNull(EvtTicketCodes.normalize('3F9A-0C21-B7E4-58D0-0000'));
  }
}
