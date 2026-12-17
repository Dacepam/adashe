@IsTest
private class MemberTriggerTest {

    @IsTest
    static void testUserChangeExecutesTrigger() {
        Member__c member = new Member__c(
            Name = 'Trigger Coverage Member'
        );

        insert member;

        Test.startTest();

        member.User__c = UserInfo.getUserId();
        update member;

        Test.stopTest();

        Member__c updatedMember = [
            SELECT Id, User__c
            FROM Member__c
            WHERE Id = :member.Id
        ];

        System.assertEquals(
            UserInfo.getUserId(),
            updatedMember.User__c,
            'The Member should be linked to the updated User.'
        );
    }

    @IsTest
    static void preventsDuplicateUserLinksOnInsertAndUpdate() {
        Id linkedUserId = UserInfo.getUserId();
        Member__c firstMember = new Member__c(Name = 'First linked Member', User__c = linkedUserId);
        insert firstMember;

        Database.SaveResult duplicateInsert = Database.insert(
            new Member__c(Name = 'Duplicate linked Member', User__c = linkedUserId), false
        );
        System.assertEquals(false, duplicateInsert.isSuccess());

        Member__c unlinkedMember = new Member__c(Name = 'Unlinked Member');
        insert unlinkedMember;
        unlinkedMember.User__c = linkedUserId;
        Database.SaveResult duplicateUpdate = Database.update(unlinkedMember, false);
        System.assertEquals(false, duplicateUpdate.isSuccess());

        unlinkedMember = [SELECT User__c FROM Member__c WHERE Id = :unlinkedMember.Id];
        System.assertEquals(null, unlinkedMember.User__c, 'Failed link updates must leave the record unchanged.');
    }
}
