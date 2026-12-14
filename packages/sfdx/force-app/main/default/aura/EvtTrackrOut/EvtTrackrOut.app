<!--
    Lightning Out host for the public Visualforce pages (EvtRegister, EvtTicket).
    ltng:allowGuestAccess lets the Salesforce Site guest user load it.
-->
<aura:application access="GLOBAL" extends="ltng:outApp" implements="ltng:allowGuestAccess">
    <aura:dependency resource="c:evtRegister" />
    <aura:dependency resource="c:evtTicket" />
</aura:application>
