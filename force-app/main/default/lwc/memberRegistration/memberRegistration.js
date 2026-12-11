import { LightningElement } from 'lwc';
import registerMember from '@salesforce/apex/AdasheMemberOnboardingController.registerMember';
import validateInvitation from '@salesforce/apex/AdasheMemberOnboardingController.validateInvitation';

export default class MemberRegistration extends LightningElement {
    token = '';
    firstName = '';
    lastName = '';
    email = '';
    password = '';
    confirmPassword = '';
    isLoading = false;
    isComplete = false;
    errorMessage = '';
    successMessage = '';

    connectedCallback() {
        const params = new URLSearchParams(window.location.search);
        this.token = params.get('code') || '';
        if (this.token) this.checkInvitation();
    }

    handleTokenChange(event) {
        this.token = event.target.value.trim();
        this.email = '';
        this.errorMessage = '';
        if (this.token) this.checkInvitation();
    }

    async checkInvitation() {
        this.isLoading = true;
        try {
            this.email = await validateInvitation({ token: this.token });
        } catch (error) {
            this.errorMessage = error?.body?.message || 'This invitation is invalid or has expired.';
        } finally {
            this.isLoading = false;
        }
    }
    handleFirstNameChange(event) { this.firstName = event.target.value; }
    handleLastNameChange(event) { this.lastName = event.target.value; }
    handleEmailChange(event) { this.email = event.target.value; }
    handlePasswordChange(event) { this.password = event.target.value; }
    handleConfirmPasswordChange(event) { this.confirmPassword = event.target.value; }

    async handleRegister() {
        this.errorMessage = '';
        this.successMessage = '';
        const inputs = [...this.template.querySelectorAll('lightning-input')];
        if (!inputs.every(input => input.reportValidity())) return;
        this.isLoading = true;
        try {
            const result = await registerMember({
                token: this.token,
                firstName: this.firstName,
                lastName: this.lastName,
                email: this.email,
                password: this.password,
                confirmPassword: this.confirmPassword
            });
            this.isComplete = result.success;
            this.successMessage = result.message;
        } catch (error) {
            this.errorMessage = error?.body?.message || 'Registration could not be completed. Please contact Adashe support.';
        } finally {
            this.isLoading = false;
            this.password = '';
            this.confirmPassword = '';
        }
    }
}