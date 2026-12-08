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
}
