@IsTest
private class EvtTicketTriggerTest {
  @IsTest
  static void fillsMissingCodeAndStatus() {
    evttrackr_EvtTrackrEvent__c evt = new evttrackr_EvtTrackrEvent__c(
      Name = 'Sample Staff Party'
    );
    insert evt;
    List<evttrackr_EvtTrackrTicket__c> tickets = new List<evttrackr_EvtTrackrTicket__c>{
      new evttrackr_EvtTrackrTicket__c(
        Name = 'Walk-in',
        evttrackr_EvtTrackrEvent__c = evt.Id
      ),
      new evttrackr_EvtTrackrTicket__c(
        Name = 'Kept',
        evttrackr_EvtTrackrEvent__c = evt.Id,
        evttrackr_TicketCode__c = 'CAFE-0000-0000-0001',
        evttrackr_Status__c = 'Cancelled'
      )
    };
    insert tickets;

    Map<String, evttrackr_EvtTrackrTicket__c> byName = new Map<String, evttrackr_EvtTrackrTicket__c>();
    for (evttrackr_EvtTrackrTicket__c t : [
      SELECT Name, evttrackr_TicketCode__c, evttrackr_Status__c
      FROM evttrackr_EvtTrackrTicket__c
    ]) {
      byName.put(t.Name, t);
    }
    Assert.isTrue(
      Pattern.matches(
        '[0-9A-F]{4}(-[0-9A-F]{4}){3}',
        byName.get('Walk-in').evttrackr_TicketCode__c
      )
    );
    Assert.areEqual('Registered', byName.get('Walk-in').evttrackr_Status__c);
    Assert.areEqual(
      'CAFE-0000-0000-0001',
      byName.get('Kept').evttrackr_TicketCode__c
    );
    Assert.areEqual('Cancelled', byName.get('Kept').evttrackr_Status__c);
  }
}
