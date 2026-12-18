@IsTest
private class MembershipActivationHandlerTest {

    @IsTest
    static void stampsNewActivationDate() {
        Membership__c membership = createMembership('Suspended');

        Database.SaveResult saveResult = Database.update(
            new Membership__c(Id = membership.Id, Status__c = 'Active'),
            false
        );

        if (!saveResult.isSuccess()) {
            List<String> errors = new List<String>();
            for (Database.Error err : saveResult.getErrors()) {
                errors.add(
                    'Status: ' + err.getStatusCode()
                    + ' | Message: ' + err.getMessage()
                    + ' | Fields: ' + String.join(err.getFields(), ', ')
                );
            }
            System.assert(saveResult.isSuccess(), String.join(errors, '\\n'));
        }

        Membership__c result = [
            SELECT Activation_Date__c, Status__c
            FROM Membership__c
            WHERE Id = :membership.Id
        ];

        System.assertEquals('Active', result.Status__c);
        System.assertEquals(Date.today(), result.Activation_Date__c);
    }

    @IsTest
    static void stampsReactivationDate() {
        Membership__c membership = createMembership('Suspended');

        update new Membership__c(Id = membership.Id, Status__c = 'Active');
        update new Membership__c(Id = membership.Id, Status__c = 'Suspended');
        update new Membership__c(Id = membership.Id, Status__c = 'Active');

        Membership__c result = [
            SELECT Activation_Date__c
            FROM Membership__c
            WHERE Id = :membership.Id
        ];

        System.assertEquals(Date.today(), result.Activation_Date__c);
    }

    @IsTest
    static void preservesEstablishedActivationDate() {
        Membership__c membership = createMembership('Suspended');

        update new Membership__c(Id = membership.Id, Status__c = 'Active');

        Date originalDate = [
            SELECT Activation_Date__c
            FROM Membership__c
            WHERE Id = :membership.Id
        ].Activation_Date__c;

        update new Membership__c(
            Id = membership.Id,
            Activation_Date__c = Date.today().addDays(-10)
        );

        Membership__c result = [
            SELECT Activation_Date__c
            FROM Membership__c
            WHERE Id = :membership.Id
        ];

        System.assertEquals(originalDate, result.Activation_Date__c);
    }

    @IsTest
    static void clearsDateForNewInactiveMembership() {
        Membership__c membership = createMembership('Suspended');

        System.assertEquals(null, membership.Activation_Date__c);
    }

    @IsTest
    static void handlesLegacyFixtureMembership() {
        Id memberId = createMember();

        MembershipActivationHandler.legacyFixtureMemberIds.add(memberId);

        Membership__c membership = new Membership__c(
            Member__c = memberId,
            Savings_Group__c = createGroup(),
            Status__c = 'Active'
        );

        insert membership;

        System.assertEquals(
            null,
            [
                SELECT Activation_Date__c
                FROM Membership__c
                WHERE Id = :membership.Id
            ].Activation_Date__c
        );
    }

    @IsTest
    static void rejectsMismatchedVerifiedBackfillDate() {
        Membership__c membership = createMembership('Suspended');

        update new Membership__c(Id = membership.Id, Status__c = 'Active');

        Membership__c prior = membership.clone(true, true, false, false);
        prior.Activation_Date__c = null;

        Membership__c current = membership.clone(true, true, false, false);
        current.Activation_Date__c = Date.today().addDays(-5);

        Map<Id, Membership__c> oldMap =
            new Map<Id, Membership__c>{ membership.Id => prior };

        MembershipActivationHandler.legacyFixtureMemberIds.clear();

        Test.startTest();
        MembershipActivationHandler.stampActivation(
            new List<Membership__c>{ current },
            oldMap
        );
        Test.stopTest();

        System.assertEquals(
            null,
            current.Activation_Date__c,
            'An unverified backfill date must not be accepted.'
        );
    }

    @IsTest
    static void doesNotScheduleUnchangedMemberships() {
        Membership__c membership = createMembership('Suspended');

        update new Membership__c(Id = membership.Id, Status__c = 'Active');

        Membership__c current = [
            SELECT Id, Status__c, Activation_Date__c
            FROM Membership__c
            WHERE Id = :membership.Id
        ];

        Membership__c prior = current.clone(true, true, false, false);

        Test.startTest();
        MembershipActivationHandler.scheduleActivated(
            new List<Membership__c>{ current },
            new Map<Id, Membership__c>{ current.Id => prior }
        );
        Test.stopTest();

        System.assertEquals('Active', current.Status__c);
    }

    @IsTest
    static void doesNotScheduleInactiveMemberships() {
        Membership__c membership = createMembership('Suspended');

        Membership__c prior = membership.clone(true, true, false, false);

        Test.startTest();
        MembershipActivationHandler.scheduleActivated(
            new List<Membership__c>{ membership },
            new Map<Id, Membership__c>{ membership.Id => prior }
        );
        Test.stopTest();

        System.assertEquals('Suspended', membership.Status__c);
    }

    private static Membership__c createMembership(String status) {
        Id memberId = createMember();
        Id groupId = createGroup();

        Membership__c membership = new Membership__c(
            Member__c = memberId,
            Savings_Group__c = groupId,
            Status__c = status
        );

        insert membership;
        return membership;
    }

    private static Id createMember() {
        Member__c member = new Member__c(
            Name = 'Handler Test Member'
        );
        insert member;
        return member.Id;
    }

    private static Id createGroup() {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Handler Test Group'
        );
        insert groupRecord;
        return groupRecord.Id;
    }
}
