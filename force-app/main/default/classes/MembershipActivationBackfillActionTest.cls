@IsTest
private class MembershipActivationBackfillActionTest {
    private static User adminUser() {
        Profile p=[SELECT Id FROM Profile WHERE UserType='Standard' LIMIT 1];
        String unique='backfill'+System.currentTimeMillis()+'@example.org';
        User u=new User(Alias='bfadmin',Email=unique,EmailEncodingKey='UTF-8',LastName='Backfill',LanguageLocaleKey='en_US',LocaleSidKey='en_US',TimeZoneSidKey='Africa/Lagos',Username=unique,ProfileId=p.Id);
        insert u;
        PermissionSet ps=[SELECT Id FROM PermissionSet WHERE Name='Adashe_Platform_Admin' LIMIT 1];
        insert new PermissionSetAssignment(AssigneeId=u.Id,PermissionSetId=ps.Id);
        return u;
    }
    private static Membership__c membership(String status) {
        return createMembership(status);
    }

    private static Membership__c membership(String status, User runAsUser) {
        Membership__c created;
        System.runAs(runAsUser) {
            created = createMembership(status);
        }
        return created;
    }

    private static Membership__c createMembership(String status) {
        Savings_Group__c g = new Savings_Group__c(
            Name = 'Backfill Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 100,
            Frequency__c = 'Monthly',
            Platform_Administrator__c = UserInfo.getUserId()
        );
        insert g;

        Member__c m = new Member__c(Name = 'Backfill Member');
        insert m;

        Membership__c ms = new Membership__c(
            Member__c = m.Id,
            Savings_Group__c = g.Id,
            Status__c = status
        );

        if (status == 'Active') {
            MembershipActivationHandler.legacyFixtureMemberIds.add(m.Id);
        }

        try {
            insert ms;
        } finally {
            MembershipActivationHandler.legacyFixtureMemberIds.remove(m.Id);
        }

        return ms;
    }

    @IsTest
    static void authorizedBackfillWritesAuditAndSchedules() {
        User u = adminUser();
        Membership__c ms = membership('Active', u);

        Date verifiedDate = Date.today().addDays(-20);

        Savings_Cycle__c cycle;
        System.runAs(u) {
            cycle = new Savings_Cycle__c(
                Name = 'Backfill Integration Cycle',
                Savings_Group__c = ms.Savings_Group__c,
                Start_Date__c = verifiedDate,
                End_Date__c = verifiedDate.addMonths(2),
                Status__c = 'Draft'
            );
            insert cycle;
            SavingsCycleActivationService.activateCycle(cycle.Id);
        }

        System.assertEquals(
            0,
            [SELECT COUNT() FROM Contribution__c
             WHERE Membership__c = :ms.Id]
        );

        System.runAs(u) {
            MembershipActivationBackfillAction.Request r =
                new MembershipActivationBackfillAction.Request();

            r.membershipId = ms.Id;
            r.verifiedActivationDate = verifiedDate;
            r.reason = 'Verified from signed register REF-17';

            Test.startTest();

            List<MembershipActivationBackfillAction.Result> result =
                MembershipActivationBackfillAction.backfill(
                    new List<MembershipActivationBackfillAction.Request>{r}
                );

            Test.stopTest();

            System.assertEquals(true, result[0].success);
        }

        Membership__c saved = [
            SELECT Activation_Date__c
            FROM Membership__c
            WHERE Id = :ms.Id
        ];

        System.assertEquals(verifiedDate, saved.Activation_Date__c);

        Membership_Activation_Audit__c a = [
            SELECT Membership__c, Verified_Date__c, Reason__c,
                   Administrator__c, CreatedDate
            FROM Membership_Activation_Audit__c
            WHERE Membership__c = :ms.Id
        ];

        System.assertEquals(ms.Id, a.Membership__c);
        System.assertEquals(verifiedDate, a.Verified_Date__c);
        System.assertEquals(
            'Verified from signed register REF-17',
            a.Reason__c
        );
        System.assertEquals(u.Id, a.Administrator__c);
        System.assertNotEquals(null, a.CreatedDate);

        List<Contribution__c> generated = [
            SELECT Due_Date__c, Amount_Due__c, Status__c
            FROM Contribution__c
            WHERE Membership__c = :ms.Id
            AND Savings_Cycle__c = :cycle.Id
            ORDER BY Due_Date__c
        ];

        System.assertEquals(
            3,
            generated.size(),
            'Backfill should generate the three monthly obligations.'
        );

        System.assertEquals(verifiedDate, generated[0].Due_Date__c);
        System.assertEquals(verifiedDate.addMonths(1), generated[1].Due_Date__c);
        System.assertEquals(verifiedDate.addMonths(2), generated[2].Due_Date__c);

        for (Contribution__c contribution : generated) {
            System.assertEquals(100, contribution.Amount_Due__c);
            System.assertEquals('Pending', contribution.Status__c);
            System.assert(
                contribution.Due_Date__c >= verifiedDate,
                'No contribution may precede the verified activation date.'
            );
        }
    }

    @IsTest static void bulkBackfillUpdatesMultipleMembershipsAndAudits() {
        Date expectedOne = Date.today().addDays(-3);
        Date expectedTwo = Date.today().addDays(-7);
        User u=adminUser(); Membership__c one=membership('Active', u); Membership__c two=membership('Active', u);
        System.runAs(u) {
            MembershipActivationBackfillAction.Request a=new MembershipActivationBackfillAction.Request();a.membershipId=one.Id;a.verifiedActivationDate=expectedOne;a.reason='register A';
            MembershipActivationBackfillAction.Request b=new MembershipActivationBackfillAction.Request();b.membershipId=two.Id;b.verifiedActivationDate=expectedTwo;b.reason='register B';
            List<MembershipActivationBackfillAction.Result> result=MembershipActivationBackfillAction.backfill(new List<MembershipActivationBackfillAction.Request>{a,b});
            System.assertEquals(2,result.size());System.assertEquals(true,result[0].success);System.assertEquals(true,result[1].success);
        }
        Set<Id> membershipIds = new Set<Id>{one.Id, two.Id};
        System.assertEquals(2, [
            SELECT COUNT()
            FROM Membership_Activation_Audit__c
            WHERE Membership__c IN :membershipIds
        ]);
        Map<Id, Membership__c> saved = new Map<Id, Membership__c>([
            SELECT Id, Activation_Date__c
            FROM Membership__c
            WHERE Id IN :membershipIds
        ]);
        System.assertEquals(expectedOne, saved.get(one.Id).Activation_Date__c);
        System.assertEquals(expectedTwo, saved.get(two.Id).Activation_Date__c);
    }
    @IsTest
    static void rejectsBackfillForUnassignedGroup() {
        User administrator = adminUser();
        Membership__c membershipRecord = membership('Active', administrator);
        Id unrelatedUserId = UserInfo.getUserId();

        System.runAs(administrator) {
            Savings_Group__c groupRecord = [
                SELECT Id, Platform_Administrator__c
                FROM Savings_Group__c
                WHERE Id = :membershipRecord.Savings_Group__c
            ];
            groupRecord.Platform_Administrator__c = unrelatedUserId;
            update groupRecord;

            MembershipActivationBackfillAction.Request request =
                new MembershipActivationBackfillAction.Request();
            request.membershipId = membershipRecord.Id;
            request.verifiedActivationDate = Date.today().addDays(-2);
            request.reason = 'Must be rejected outside assigned group';

            List<MembershipActivationBackfillAction.Result> results =
                MembershipActivationBackfillAction.backfill(
                    new List<MembershipActivationBackfillAction.Request>{ request }
                );
            System.assertEquals(false, results[0].success);
            System.assert(
                results[0].message.contains('not authorized'),
                'The rejection must identify the group authorization boundary.'
            );
        }
        System.assertEquals(null, [
            SELECT Activation_Date__c
            FROM Membership__c
            WHERE Id = :membershipRecord.Id
        ].Activation_Date__c);
    }

    @IsTest static void rejectsOverlongReasonWithoutChanges() {
        User u=adminUser(); Membership__c ms=membership('Active', u);
        System.runAs(u) {
            String tooLong='';for(Integer i=0;i<256;i++) tooLong+='x';
            MembershipActivationBackfillAction.Request r=new MembershipActivationBackfillAction.Request();r.membershipId=ms.Id;r.verifiedActivationDate=Date.today().addDays(-1);r.reason=tooLong;
            List<MembershipActivationBackfillAction.Result> results = MembershipActivationBackfillAction.backfill(new List<MembershipActivationBackfillAction.Request>{r});
            System.assertEquals(false, results[0].success);
        }
        System.assertEquals(null,[SELECT Activation_Date__c FROM Membership__c WHERE Id=:ms.Id].Activation_Date__c);
        System.assertEquals(0,[SELECT count() FROM Membership_Activation_Audit__c WHERE Membership__c=:ms.Id]);
    }
    @IsTest static void rejectsInvalidAndOverwriteRequests() {
        User u=adminUser(); Membership__c ms=membership('Active', u);
        System.runAs(u) {
            MembershipActivationBackfillAction.Request r=new MembershipActivationBackfillAction.Request();r.membershipId=ms.Id;r.reason='evidence';
            List<MembershipActivationBackfillAction.Result> out=MembershipActivationBackfillAction.backfill(new List<MembershipActivationBackfillAction.Request>{r});System.assertEquals(false,out[0].success);
            r.verifiedActivationDate=Date.today().addDays(-1);r.reason='';out=MembershipActivationBackfillAction.backfill(new List<MembershipActivationBackfillAction.Request>{r});System.assertEquals(false,out[0].success);
        }
        ms=[SELECT Activation_Date__c FROM Membership__c WHERE Id=:ms.Id];System.assertEquals(null,ms.Activation_Date__c);
    }
    @IsTest static void auditCannotBeChangedOrDeleted() {
        User u=adminUser(); Membership__c ms=membership('Active', u); Id auditId;
        System.runAs(u) {
            MembershipActivationBackfillAction.Request r =
                new MembershipActivationBackfillAction.Request();
            r.membershipId = ms.Id;
            r.verifiedActivationDate = Date.today().addDays(-2);
            r.reason = 'evidence';

            List<MembershipActivationBackfillAction.Result> result =
                MembershipActivationBackfillAction.backfill(
                    new List<MembershipActivationBackfillAction.Request>{r}
                );

            System.assertEquals(true, result[0].success);
        }
        auditId=[SELECT Id FROM Membership_Activation_Audit__c WHERE Membership__c=:ms.Id].Id;
        System.assertEquals(false,Database.update(new Membership_Activation_Audit__c(Id=auditId),false).isSuccess());
        System.assertEquals(false,Database.delete(new Membership_Activation_Audit__c(Id=auditId),false).isSuccess());
    }
    @IsTest static void rejectsMissingIdAndInactiveMembership() {
        User u=adminUser(); Membership__c inactive=membership('Suspended', u);
        System.runAs(u) {
            MembershipActivationBackfillAction.Request missing=new MembershipActivationBackfillAction.Request();missing.verifiedActivationDate=Date.today().addDays(-1);missing.reason='proof';
            MembershipActivationBackfillAction.Request rejected=new MembershipActivationBackfillAction.Request();rejected.membershipId=inactive.Id;rejected.verifiedActivationDate=Date.today().addDays(-1);rejected.reason='proof';
            List<MembershipActivationBackfillAction.Result> result=MembershipActivationBackfillAction.backfill(new List<MembershipActivationBackfillAction.Request>{missing,rejected});
            System.assertEquals(2,result.size());System.assertEquals(false,result[0].success);System.assertEquals(false,result[1].success);
        }
    }
    @IsTest static void rejectsUnauthorizedInvocation() {
        Profile p=[SELECT Id FROM Profile WHERE UserType='Standard' LIMIT 1];String unique='noadmin'+System.currentTimeMillis()+'@example.org';
        User u=new User(Alias='nobf',Email=unique,EmailEncodingKey='UTF-8',LastName='No Admin',LanguageLocaleKey='en_US',LocaleSidKey='en_US',TimeZoneSidKey='Africa/Lagos',Username=unique,ProfileId=p.Id);insert u;
        Membership__c ms=membership('Active', u);
        Boolean denied=false;
        System.runAs(u) { try { MembershipActivationBackfillAction.backfill(new List<MembershipActivationBackfillAction.Request>()); } catch (AuraHandledException e) { denied=true; } }
        System.assertEquals(true,denied);
        System.assertEquals(null,[SELECT Activation_Date__c FROM Membership__c WHERE Id=:ms.Id].Activation_Date__c);
    }
    @IsTest
    static void rejectsOverwriteForActiveMembership() {
        User u = adminUser();
        Membership__c ms = membership('Active', u);
        Date verifiedDate = Date.today().addDays(-10);

        System.runAs(u) {
            MembershipActivationBackfillAction.Request initialRequest =
                new MembershipActivationBackfillAction.Request();
            initialRequest.membershipId = ms.Id;
            initialRequest.verifiedActivationDate = verifiedDate;
            initialRequest.reason = 'Original verified evidence';

            List<MembershipActivationBackfillAction.Result> initialResult =
                MembershipActivationBackfillAction.backfill(
                    new List<MembershipActivationBackfillAction.Request>{
                        initialRequest
                    }
                );

            System.assertEquals(true, initialResult[0].success);

            MembershipActivationBackfillAction.Request overwriteRequest =
                new MembershipActivationBackfillAction.Request();
            overwriteRequest.membershipId = ms.Id;
            overwriteRequest.verifiedActivationDate = Date.today().addDays(-5);
            overwriteRequest.reason = 'Attempted overwrite';

            List<MembershipActivationBackfillAction.Result> overwriteResult =
                MembershipActivationBackfillAction.backfill(
                    new List<MembershipActivationBackfillAction.Request>{
                        overwriteRequest
                    }
                );

            System.assertEquals(false, overwriteResult[0].success);
        }

        System.assertEquals(
            verifiedDate,
            [SELECT Activation_Date__c FROM Membership__c WHERE Id = :ms.Id]
                .Activation_Date__c
        );

        System.assertEquals(
            1,
            [SELECT COUNT() FROM Membership_Activation_Audit__c
             WHERE Membership__c = :ms.Id]
        );
    }

    @IsTest
    static void schedulingFailureRollsBackBackfill() {
        User administrator = adminUser();
        System.runAs(administrator) {
            Membership__c ms = membership('Active');
            Date start = Date.today().addDays(-7);
            Savings_Cycle__c cycle = new Savings_Cycle__c(Name='Rollback cycle',
            Savings_Group__c=ms.Savings_Group__c, Start_Date__c=start,
            End_Date__c=Date.today().addDays(14), Status__c='Draft');
            insert cycle;
            SavingsCycleActivationService.activateCycle(cycle.Id);
            // A conflicting historical key must abort scheduling and the backfill.
            String key = String.valueOf(cycle.Id) + '|' + String.valueOf(ms.Id) + '|' + String.valueOf(start);
            insert new Contribution__c(Savings_Cycle__c=cycle.Id, Membership__c=ms.Id,
                Due_Date__c=start.addDays(1), Schedule_Key__c=key, Amount_Due__c=100,
                Amount_Paid__c=0, Status__c='Pending');
            MembershipActivationBackfillAction.Request request = new MembershipActivationBackfillAction.Request();
            request.membershipId = ms.Id;
            request.verifiedActivationDate = start;
            request.reason = 'Verified rollback fixture';
            Boolean failed = false;
            try {
                MembershipActivationBackfillAction.backfill(new List<MembershipActivationBackfillAction.Request>{request});
            } catch (AuraHandledException e) {
                failed = true;
            }
            System.assertEquals(true, failed);
            System.assertEquals(null, [SELECT Activation_Date__c FROM Membership__c WHERE Id=:ms.Id].Activation_Date__c);
            System.assertEquals(0, [SELECT COUNT() FROM Membership_Activation_Audit__c WHERE Membership__c=:ms.Id]);
            System.assertEquals(1, [SELECT COUNT() FROM Contribution__c WHERE Membership__c=:ms.Id]);
        }
    }

    @IsTest
    static void rejectsFutureDateAndDuplicateIds() {
        User administrator = adminUser();
        System.runAs(administrator) {
            Membership__c ms = membership('Active');
            MembershipActivationBackfillAction.Request futureRequest = new MembershipActivationBackfillAction.Request();
            futureRequest.membershipId = ms.Id;
            futureRequest.verifiedActivationDate = Date.today().addDays(1);
            futureRequest.reason = 'Future fixture';
            MembershipActivationBackfillAction.Request valid = new MembershipActivationBackfillAction.Request();
            valid.membershipId = ms.Id;
            valid.verifiedActivationDate = Date.today().addDays(-2);
            valid.reason = 'Verified fixture';
            List<MembershipActivationBackfillAction.Result> results = MembershipActivationBackfillAction.backfill(
                new List<MembershipActivationBackfillAction.Request>{futureRequest, valid, valid});
            System.assertEquals(3, results.size());
            System.assertEquals(false, results[0].success);
            System.assertEquals(true, results[1].success);
            System.assertEquals(false, results[2].success);
            System.assertEquals(Date.today().addDays(-2),
                [SELECT Activation_Date__c FROM Membership__c WHERE Id=:ms.Id].Activation_Date__c);
            System.assertEquals(1, [SELECT COUNT() FROM Membership_Activation_Audit__c WHERE Membership__c=:ms.Id]);
        }
    }

    @IsTest
    static void unrelatedUpdatesPreserveActivationDate() {
        Membership__c ms = membership('Suspended');
        ms.Status__c = 'Active';
        update ms;
        Date original = [SELECT Activation_Date__c FROM Membership__c WHERE Id=:ms.Id].Activation_Date__c;
        System.assertEquals(Date.today(), original);
        ms.Activation_Date__c = Date.today().addDays(-1);
        update ms;
        System.assertEquals(original, [SELECT Activation_Date__c FROM Membership__c WHERE Id=:ms.Id].Activation_Date__c);
        ms.Activation_Date__c = null;
        update ms;
        System.assertEquals(original, [SELECT Activation_Date__c FROM Membership__c WHERE Id=:ms.Id].Activation_Date__c);
    }
}
