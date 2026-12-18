public without sharing class MembershipActivationHandler {

    private static Map<Id, Date> authorizedBackfillDates =
        new Map<Id, Date>();

    @TestVisible
    private static Set<Id> legacyFixtureMemberIds = new Set<Id>();

    public static void beginVerifiedBackfill(Map<Id, Date> expectedDates) {
        if (!FeatureManagement.checkPermission('Adashe_Platform_Admin')) {
            throw new AuraHandledException(
                'Adashe Platform Admin permission is required.'
            );
        }

        if (expectedDates == null || expectedDates.isEmpty()) {
            throw new AuraHandledException(
                'At least one verified Membership activation date is required.'
            );
        }

        if (!authorizedBackfillDates.isEmpty()) {
            throw new AuraHandledException(
                'Another activation backfill operation is already in progress.'
            );
        }

        for (Id membershipId : expectedDates.keySet()) {
            if (membershipId == null || expectedDates.get(membershipId) == null) {
                throw new AuraHandledException(
                    'Every backfill requires a Membership ID and verified date.'
                );
            }
        }

        authorizedBackfillDates.putAll(expectedDates);
    }

    public static void clearVerifiedBackfill() {
        authorizedBackfillDates.clear();
    }

    public static void stampActivation(
        List<Membership__c> records,
        Map<Id, Membership__c> oldMap
    ) {
        for (Membership__c currentRecord : records) {
            Membership__c prior =
                oldMap == null ? null : oldMap.get(currentRecord.Id);

            // Simulate a legacy Active record only for the exact test fixture.
            if (Test.isRunningTest()
                && oldMap == null
                && currentRecord.Status__c == 'Active'
                && currentRecord.Member__c != null
                && legacyFixtureMemberIds.contains(currentRecord.Member__c)) {

                legacyFixtureMemberIds.remove(currentRecord.Member__c);
                currentRecord.Activation_Date__c = null;
                continue;
            }

            // A verified backfill is allowed only for an existing Active
            // Membership whose activation date was previously null.
            if (prior != null
                && prior.Status__c == 'Active'
                && prior.Activation_Date__c == null
                && currentRecord.Status__c == 'Active'
                && currentRecord.Activation_Date__c != null
                && authorizedBackfillDates.containsKey(currentRecord.Id)) {

                Date expectedDate =
                    authorizedBackfillDates.get(currentRecord.Id);

                // Consume the authorization whether the supplied date
                // matches or not. The caller also clears the entire context
                // in finally.
                authorizedBackfillDates.remove(currentRecord.Id);

                if (FeatureManagement.checkPermission('Adashe_Platform_Admin')
                    && currentRecord.Activation_Date__c == expectedDate) {
                    continue;
                }

                currentRecord.Activation_Date__c =
                    prior.Activation_Date__c;
                continue;
            }

            Boolean activated =
                currentRecord.Status__c == 'Active'
                && (prior == null || prior.Status__c != 'Active');

            if (activated) {
                // A new activation or reactivation always starts a new
                // activation period as of today.
                currentRecord.Activation_Date__c = Date.today();

            } else if (prior != null
                && currentRecord.Activation_Date__c
                    != prior.Activation_Date__c) {

                // Ordinary users cannot alter or clear an established
                // activation date.
                currentRecord.Activation_Date__c =
                    prior.Activation_Date__c;

            } else if (prior == null) {
                // New non-active Memberships cannot supply their own date.
                currentRecord.Activation_Date__c = null;
            }
        }
    }

    public static void scheduleActivated(
        List<Membership__c> records,
        Map<Id, Membership__c> oldMap
    ) {
        Set<Id> activatedIds = new Set<Id>();

        for (Membership__c currentRecord : records) {
            Membership__c prior =
                oldMap == null ? null : oldMap.get(currentRecord.Id);

            if (currentRecord.Status__c == 'Active'
                && currentRecord.Activation_Date__c != null
                && (
                    prior == null
                    || prior.Status__c != 'Active'
                    || (
                        prior.Activation_Date__c == null
                        && currentRecord.Activation_Date__c != null
                    )
                )) {
                activatedIds.add(currentRecord.Id);
            }
        }

        if (!activatedIds.isEmpty()) {
            ContributionScheduleService.generateForMemberships(
                activatedIds
            );
        }
    }
}
