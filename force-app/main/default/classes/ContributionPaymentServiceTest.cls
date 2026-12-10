@IsTest
private class ContributionPaymentServiceTest {

    @TestSetup
    static void setupData() {
        Savings_Group__c grp = new Savings_Group__c(
            Name = 'Payment Test Group',
            Group_Type__c = 'Savings With Interest',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert grp;

        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Payment Test Cycle',
            Savings_Group__c = grp.Id,
            Start_Date__c = Date.today().addDays(-30),
            End_Date__c = Date.today().addMonths(2),
            Interest_Rate__c = 10,
            Interest_Type__c = 'Simple',
            Interest_Period_End__c = Date.today().addDays(-5)
        );
        insert cycle;

        Member__c memberRecord = new Member__c(
            Name = 'Payment Test Member',
            User__c = UserInfo.getUserId()
        );
        insert memberRecord;

        Membership__c membership = new Membership__c(
            Member__c = memberRecord.Id,
            Savings_Group__c = grp.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today().addDays(-30)
        );
        insert membership;

        insert new Contribution__c(
            Savings_Cycle__c = cycle.Id,
            Membership__c = membership.Id,
            Due_Date__c = Date.today(),
            Amount_Due__c = 5000,
            Amount_Paid__c = 0,
            Status__c = 'Pending',
            Interest_Eligible__c = false
        );
    }

    private static Contribution__c getContribution() {
        return [
            SELECT Id, Status__c, Amount_Due__c, Amount_Paid__c,
                   Paid_Date__c, Interest_Eligible__c
            FROM Contribution__c
            LIMIT 1
        ];
    }

    @IsTest
    static void recordsPaymentAndCalculatesInterestEligibility() {
        Contribution__c contribution = getContribution();

        Test.startTest();
        ContributionPaymentService.recordPayment(
            contribution.Id,
            5000,
            Date.today()
        );
        Test.stopTest();

        contribution = getContribution();

        System.assertEquals('Paid', contribution.Status__c);
        System.assertEquals(5000, contribution.Amount_Paid__c);
        System.assertEquals(Date.today(), contribution.Paid_Date__c);
        System.assertEquals(false, contribution.Interest_Eligible__c);
    }

    @IsTest
    static void recordsInterestEligiblePayment() {
        Contribution__c contribution = getContribution();
        Date eligibleDate = Date.today().addDays(-10);

        Test.startTest();
        ContributionPaymentService.recordPayment(
            contribution.Id,
            5000,
            eligibleDate
        );
        Test.stopTest();

        contribution = getContribution();

        System.assertEquals('Paid', contribution.Status__c);
        System.assertEquals(true, contribution.Interest_Eligible__c);
        System.assertEquals(eligibleDate, contribution.Paid_Date__c);
    }

    @IsTest
    static void rejectsPartialPayment() {
        Contribution__c contribution = getContribution();

        Boolean thrown = false;

        try {
            ContributionPaymentService.recordPayment(
                contribution.Id,
                1000,
                Date.today()
            );
        } catch (AuraHandledException e) {
            thrown = true;
        }

        System.assert(thrown, 'Partial payment should be rejected.');
    }

    @IsTest
    static void allowsWaiverStatus() {
        Contribution__c contribution = getContribution();

        ContributionPaymentService.updateStatus(
            contribution.Id,
            'Waived'
        );

        contribution = getContribution();

        System.assertEquals('Waived', contribution.Status__c);
        System.assertEquals(0, contribution.Amount_Paid__c);
        System.assertEquals(null, contribution.Paid_Date__c);
        System.assertEquals(false, contribution.Interest_Eligible__c);
    }

    @IsTest
    static void allowsLateStatus() {
        Contribution__c contribution = getContribution();

        Test.startTest();
        ContributionPaymentService.updateStatus(
            contribution.Id,
            'Late'
        );
        Test.stopTest();

        contribution = getContribution();

        System.assertEquals('Late', contribution.Status__c);
    }

    @IsTest
    static void rejectsNullContributionId() {
        Integer rejected = 0;

        try {
            ContributionPaymentService.recordPayment(
                null,
                5000,
                Date.today()
            );
        } catch (AuraHandledException e) {
            rejected++;
        }

        try {
            ContributionPaymentService.updateStatus(
                null,
                'Late'
            );
        } catch (AuraHandledException e) {
            rejected++;
        }

        System.assertEquals(2, rejected);
    }

    @IsTest
    static void rejectsInvalidPaymentAmounts() {
        Contribution__c contribution = getContribution();
        Integer rejected = 0;

        try {
            ContributionPaymentService.recordPayment(
                contribution.Id,
                null,
                Date.today()
            );
        } catch (AuraHandledException e) {
            rejected++;
        }

        try {
            ContributionPaymentService.recordPayment(
                contribution.Id,
                0,
                Date.today()
            );
        } catch (AuraHandledException e) {
            rejected++;
        }

        try {
            ContributionPaymentService.recordPayment(
                contribution.Id,
                -100,
                Date.today()
            );
        } catch (AuraHandledException e) {
            rejected++;
        }

        System.assertEquals(3, rejected);
    }

    @IsTest
    static void rejectsInvalidPaymentDates() {
        Contribution__c contribution = getContribution();
        Integer rejected = 0;

        try {
            ContributionPaymentService.recordPayment(
                contribution.Id,
                5000,
                null
            );
        } catch (AuraHandledException e) {
            rejected++;
        }

        try {
            ContributionPaymentService.recordPayment(
                contribution.Id,
                5000,
                Date.today().addDays(1)
            );
        } catch (AuraHandledException e) {
            rejected++;
        }

        System.assertEquals(2, rejected);
    }

    @IsTest
    static void rejectsPaymentForWaivedContribution() {
        Contribution__c contribution = getContribution();

        ContributionPaymentService.updateStatus(
            contribution.Id,
            'Waived'
        );

        Boolean thrown = false;

        try {
            ContributionPaymentService.recordPayment(
                contribution.Id,
                5000,
                Date.today()
            );
        } catch (AuraHandledException e) {
            thrown = true;
        }

        System.assert(thrown);
    }

    @IsTest
    static void rejectsPaymentForAlreadyPaidContribution() {
        Contribution__c contribution = getContribution();

        ContributionPaymentService.recordPayment(
            contribution.Id,
            5000,
            Date.today()
        );

        Boolean thrown = false;

        try {
            ContributionPaymentService.recordPayment(
                contribution.Id,
                5000,
                Date.today()
            );
        } catch (AuraHandledException e) {
            thrown = true;
        }

        System.assert(thrown);
    }

    @IsTest
    static void rejectsUnsupportedStatus() {
        Contribution__c contribution = getContribution();
        Integer rejected = 0;

        for (String statusValue :
            new List<String>{ null, 'Pending', 'Paid', 'Cancelled' }) {
            try {
                ContributionPaymentService.updateStatus(
                    contribution.Id,
                    statusValue
                );
            } catch (AuraHandledException e) {
                rejected++;
            }
        }

        System.assertEquals(4, rejected);
    }

    @IsTest
    static void rejectsChangingPaidContributionStatus() {
        Contribution__c contribution = getContribution();

        ContributionPaymentService.recordPayment(
            contribution.Id,
            5000,
            Date.today()
        );

        Boolean thrown = false;

        try {
            ContributionPaymentService.updateStatus(
                contribution.Id,
                'Waived'
            );
        } catch (AuraHandledException e) {
            thrown = true;
        }

        System.assert(thrown);
    }
}
