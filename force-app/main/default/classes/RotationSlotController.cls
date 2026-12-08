public with sharing class RotationSlotController {
    @AuraEnabled(cacheable=true)
    public static List<RotationSlotService.MembershipOption>
        getActiveMemberships(Id cycleId) {
        return RotationSlotService.getActiveMemberships(cycleId);
    }

    @AuraEnabled
    public static void assignSlots(
        Id cycleId,
        List<RotationSlotService.AssignmentInput> assignments
    ) {
        RotationSlotService.assignSlots(cycleId, assignments);
    }
}
