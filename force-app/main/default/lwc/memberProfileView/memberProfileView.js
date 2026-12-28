import { LightningElement, wire } from 'lwc';
import getMyProfile from '@salesforce/apex/MemberExperienceController.getMyProfile';
import updateMyProfile from '@salesforce/apex/MemberExperienceController.updateMyProfile';
import { refreshApex } from '@salesforce/apex';

export default class MemberProfileView extends LightningElement {
    profile;
    email = '';
    phone = '';
    loading = true;
    saving = false;
    error;
    success;
    wiredResult;

    @wire(getMyProfile)
    wiredProfile(result) {
        this.wiredResult = result;
        this.loading = false;
        if (result.data) {
            this.profile = result.data;
            this.email = result.data.email || '';
            this.phone = result.data.phone || '';
            this.error = undefined;
        } else if (result.error) {
            this.error = result.error?.body?.message || 'Unable to load your profile.';
        }
    }

    get initials() {
        return (this.profile?.name || 'M').split(' ').filter(Boolean).slice(0,2).map(x => x[0]).join('').toUpperCase();
    }
    get saveDisabled() { return this.saving || !this.email.trim(); }
    handleEmailChange(event) { this.email = event.target.value; this.success = undefined; }
    handlePhoneChange(event) { this.phone = event.target.value; this.success = undefined; }

    async saveProfile() {
        const emailInput = this.template.querySelector('lightning-input[type="email"]');
        const phoneInput = this.template.querySelector('lightning-input[type="tel"]');
        if (!emailInput.reportValidity() || !phoneInput.reportValidity()) return;
        this.saving = true; this.error = undefined; this.success = undefined;
        try {
            await updateMyProfile({ email: this.email, phone: this.phone });
            await refreshApex(this.wiredResult);
            this.success = 'Your contact details have been updated.';
        } catch (error) {
            this.error = error?.body?.message || error?.message || 'Unable to update your profile.';
        } finally { this.saving = false; }
    }
}