import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import getGroups from '@salesforce/apex/PlatformGroupAllocationController.getGroups';
import getAdministrators from '@salesforce/apex/PlatformGroupAllocationController.getAdministrators';
import assignAdministrator from '@salesforce/apex/PlatformGroupAllocationController.assignAdministrator';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class PlatformGroupAllocation extends LightningElement {
    groups = [];
    administrators = [];
    groupsWire;
    loading = true;
    savingGroupId;

    @wire(getGroups)
    wiredGroups(result) {
        this.groupsWire = result;
        if (result.data) {
            this.groups = result.data.map((group) => ({
                ...group,
                selectedAdministratorId: group.administratorId || ''
            }));
            this.loading = false;
        } else if (result.error) {
            this.loading = false;
            this.notify('Unable to load groups', this.errorMessage(result.error), 'error');
        }
    }

    @wire(getAdministrators)
    wiredAdministrators({ data, error }) {
        if (data) {
            this.administrators = [
                { label: 'Unassigned', value: '' },
                ...data.map((user) => ({ label: user.userName, value: user.userId }))
            ];
        } else if (error) {
            this.notify('Unable to load administrators', this.errorMessage(error), 'error');
        }
    }

    get hasGroups() {
        return this.groups.length > 0;
    }

    handleAdministratorChange(event) {
        const groupId = event.currentTarget.dataset.groupId;
        const value = event.detail.value;
        this.groups = this.groups.map((group) =>
            group.groupId === groupId
                ? { ...group, selectedAdministratorId: value }
                : group
        );
    }

    async handleSave(event) {
        const groupId = event.currentTarget.dataset.groupId;
        const group = this.groups.find((row) => row.groupId === groupId);
        if (!group) return;
        this.savingGroupId = groupId;
        try {
            await assignAdministrator({
                groupId,
                administratorId: group.selectedAdministratorId || null
            });
            this.notify('Assignment saved', group.groupName + ' has been updated.', 'success');
            await refreshApex(this.groupsWire);
        } catch (error) {
            this.notify('Assignment failed', this.errorMessage(error), 'error');
        } finally {
            this.savingGroupId = undefined;
        }
    }

    isSaving(groupId) {
        return this.savingGroupId === groupId;
    }

    notify(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    errorMessage(error) {
        return error?.body?.message || error?.message || 'An unexpected error occurred.';
    }
}