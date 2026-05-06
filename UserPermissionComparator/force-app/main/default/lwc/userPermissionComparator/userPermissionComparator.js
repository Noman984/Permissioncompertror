import { LightningElement, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import searchUsers from '@salesforce/apex/UserPermissionService.searchUsers';
import compareUsers from '@salesforce/apex/UserPermissionService.compareUsers';

export default class UserPermissionComparator extends LightningElement {
    // User A
    @track selectedUserA = null;
    @track userASearchTerm = '';
    @track userASearchResults = [];
    @track showUserAResults = false;
    
    // User B
    @track selectedUserB = null;
    @track userBSearchTerm = '';
    @track userBSearchResults = [];
    @track showUserBResults = false;
    
    // Comparison results
    @track comparisonResult = null;
    @track comparisonTimestamp = null;
    @track error = null;
    @track isLoading = false; // FIXED: Missing @track property for Compare button loading
    @track isFiltering = false;
    @track currentFilter = 'all'; // REAL FIX: Shared filter state
    @track activeTabValue = '0';
    @track loadingMessage = 'Loading...';
    @track showUserInformation = false;
    
    // OPTIMIZATION: Search debounce timers with proper cleanup
    userASearchTimeout;
    userBSearchTimeout;
    
    // OPTIMIZATION: Performance cache with size limit
    permissionCache = new Map();
    MAX_CACHE_SIZE = 10; // Limit cache to 10 comparisons
    
    // OPTIMIZATION: Track in-flight requests to cancel duplicates
    activeSearchRequests = new Map();
    
    // Getters for UI logic
    get isCompareDisabled() {
        return !this.selectedUserA || !this.selectedUserB || this.isLoading;
    }
    
    get showResults() {
        return this.comparisonResult !== null && !this.isLoading;
    }
    
    get hasUserDetails() {
        return this.comparisonResult?.userADetails && this.comparisonResult?.userBDetails;
    }
    
    get userADetail() {
        return this.comparisonResult?.userADetails || {};
    }
    
    get userBDetail() {
        return this.comparisonResult?.userBDetails || {};
    }
    
    // Computed property for field comparison classes - UPDATED FOR NEW LAYOUT
    get fieldClasses() {
        if (!this.hasUserDetails) return {};
        
        const userA = this.userADetail;
        const userB = this.userBDetail;
        
        return {
            // Basic Information
            name: this.getFieldComparisonClass('Name', userA.Name, userB.Name),
            username: this.getFieldComparisonClass('Username', userA.Username, userB.Username),
            alias: this.getFieldComparisonClass('Alias', userA.Alias, userB.Alias),
            email: this.getFieldComparisonClass('Email', userA.Email, userB.Email),
            isActive: this.getFieldComparisonClass('IsActive', userA.IsActive, userB.IsActive),
            userType: this.getFieldComparisonClass('UserType', userA.UserType, userB.UserType),
            
            // License Information
            licenseType: this.getFieldComparisonClass('LicenseType', userA.Profile?.UserLicense?.Name, userB.Profile?.UserLicense?.Name),
            licenseKey: this.getFieldComparisonClass('LicenseKey', userA.Profile?.UserLicense?.LicenseDefinitionKey, userB.Profile?.UserLicense?.LicenseDefinitionKey),
            
            // Role & Profile
            profile: this.getFieldComparisonClass('Profile', userA.Profile?.Name, userB.Profile?.Name),
            role: this.getFieldComparisonClass('Role', userA.UserRole?.Name, userB.UserRole?.Name),
            manager: this.getFieldComparisonClass('Manager', userA.Manager?.Name, userB.Manager?.Name),
            
            // Location - only Country
            country: this.getFieldComparisonClass('Country', userA.Country, userB.Country),
            
            // Locale & Language - only Language
            language: this.getFieldComparisonClass('LanguageLocaleKey', userA.LanguageLocaleKey, userB.LanguageLocaleKey),
            
            // NEW: Permission Sets & Groups
            publicGroups: this.getFieldComparisonClass('PublicGroups', userA.PublicGroups__c, userB.PublicGroups__c),
            queueMemberships: this.getFieldComparisonClass('QueueMemberships', userA.QueueMemberships__c, userB.QueueMemberships__c),
            
            // Feature Permissions
            marketingUser: this.getFieldComparisonClass('UserPermissionsMarketingUser', userA.UserPermissionsMarketingUser, userB.UserPermissionsMarketingUser),
            offlineUser: this.getFieldComparisonClass('UserPermissionsOfflineUser', userA.UserPermissionsOfflineUser, userB.UserPermissionsOfflineUser),
            contentUser: this.getFieldComparisonClass('UserPermissionsSFContentUser', userA.UserPermissionsSFContentUser, userB.UserPermissionsSFContentUser),
            supportUser: this.getFieldComparisonClass('UserPermissionsSupportUser', userA.UserPermissionsSupportUser, userB.UserPermissionsSupportUser),
            knowledgeUser: this.getFieldComparisonClass('UserPermissionsKnowledgeUser', userA.UserPermissionsKnowledgeUser, userB.UserPermissionsKnowledgeUser),
            interactionUser: this.getFieldComparisonClass('UserPermissionsInteractionUser', userA.UserPermissionsInteractionUser, userB.UserPermissionsInteractionUser),
            callCenterAutoLogin: this.getFieldComparisonClass('UserPermissionsCallCenterAutoLogin', userA.UserPermissionsCallCenterAutoLogin, userB.UserPermissionsCallCenterAutoLogin)
        };
    }
    
    // NEW: Helper to get permission set list with color coding - UPDATED TO USE LABELS
    get permissionSetsList() {
        if (!this.hasUserDetails) return { userA: [], userB: [], match: true };
        
        const userA = this.userADetail;
        const userB = this.userBDetail;
        
        const userAPS = userA.PermissionSetAssignments || [];
        const userBPS = userB.PermissionSetAssignments || [];
        
        // Use Label instead of Name (API name)
        const userAPSLabels = userAPS
            .filter(ps => !ps.PermissionSetGroupId) // Exclude those from groups
            .map(ps => ps.PermissionSet?.Label || ps.PermissionSet?.Name)
            .filter(Boolean)
            .sort();
        const userBPSLabels = userBPS
            .filter(ps => !ps.PermissionSetGroupId) // Exclude those from groups
            .map(ps => ps.PermissionSet?.Label || ps.PermissionSet?.Name)
            .filter(Boolean)
            .sort();
        
        const match = JSON.stringify(userAPSLabels) === JSON.stringify(userBPSLabels);
        
        return {
            userA: userAPSLabels,
            userB: userBPSLabels,
            match: match,
            cssClass: match ? 'detail-value-match' : 'detail-value-different'
        };
    }
    
    // NEW: Helper to get permission set groups with color coding
    get permissionSetGroupsList() {
        if (!this.hasUserDetails) return { userA: [], userB: [], match: true };
        
        const userA = this.userADetail;
        const userB = this.userBDetail;
        
        const userAPS = userA.PermissionSetAssignments || [];
        const userBPS = userB.PermissionSetAssignments || [];
        
        // Get unique permission set groups
        const userAPSGNames = [...new Set(
            userAPS
                .filter(ps => ps.PermissionSetGroupId)
                .map(ps => ps.PermissionSetGroup?.DeveloperName)
                .filter(Boolean)
        )].sort();
        
        const userBPSGNames = [...new Set(
            userBPS
                .filter(ps => ps.PermissionSetGroupId)
                .map(ps => ps.PermissionSetGroup?.DeveloperName)
                .filter(Boolean)
        )].sort();
        
        const match = JSON.stringify(userAPSGNames) === JSON.stringify(userBPSGNames);
        
        return {
            userA: userAPSGNames,
            userB: userBPSGNames,
            match: match,
            cssClass: match ? 'detail-value-match' : 'detail-value-different'
        };
    }
    
    // Summary counts
    get userAOnlyCount() {
        if (!this.comparisonResult) return 0;
        return this.countAllUserAOnly();
    }
    
    get userBOnlyCount() {
        if (!this.comparisonResult) return 0;
        return this.countAllUserBOnly();
    }
    
    get commonCount() {
        if (!this.comparisonResult) return 0;
        return this.countAllCommon();
    }
    
    get differentCount() {
        if (!this.comparisonResult) return 0;
        return this.countAllDifferent();
    }
    
    // Check if categories have data
    get hasObjectPermissions() {
        return this.objectPermissionsForDisplay && this.objectPermissionsForDisplay.length > 0;
    }
    
    get hasFieldPermissions() {
        return this.fieldPermissionsForDisplay && this.fieldPermissionsForDisplay.length > 0;
    }
    
    get hasSystemPermissions() {
        return this.systemPermissionsForDisplay && this.systemPermissionsForDisplay.length > 0;
    }
    
    get hasUserPermissions() {
        return this.userPermissionsForDisplay && this.userPermissionsForDisplay.length > 0;
    }
    
    get hasApexAccess() {
        return this.apexAccessForDisplay && this.apexAccessForDisplay.length > 0;
    }
    
    // Format data for display in tables
    get objectPermissionsForDisplay() {
        if (!this.comparisonResult || !this.comparisonResult.objectPermissions) return [];
        return this.flattenComparisonDetail(this.comparisonResult.objectPermissions);
    }
    
    get fieldPermissionsForDisplay() {
        if (!this.comparisonResult || !this.comparisonResult.fieldPermissions) return [];
        return this.flattenComparisonDetail(this.comparisonResult.fieldPermissions);
    }
    
    get systemPermissionsForDisplay() {
        if (!this.comparisonResult || !this.comparisonResult.systemPermissions) return [];
        return this.flattenComparisonDetail(this.comparisonResult.systemPermissions);
    }
    
    get userPermissionsForDisplay() {
        if (!this.comparisonResult || !this.comparisonResult.userPermissions) return [];
        return this.flattenComparisonDetail(this.comparisonResult.userPermissions);
    }
    
    get apexAccessForDisplay() {
        if (!this.comparisonResult || !this.comparisonResult.apexAccess) return [];
        return this.flattenComparisonDetail(this.comparisonResult.apexAccess);
    }
    
    // Event Handlers
    handleUserASearch(event) {
        this.userASearchTerm = event.target.value;
        this.showUserAResults = false;
        
        // Debounce search
        clearTimeout(this.userASearchTimeout);
        
        if (this.userASearchTerm.length >= 2) {
            this.userASearchTimeout = setTimeout(() => {
                this.performUserASearch();
            }, 300);
        } else {
            this.userASearchResults = [];
        }
    }
    
    handleUserBSearch(event) {
        this.userBSearchTerm = event.target.value;
        this.showUserBResults = false;
        
        // Debounce search
        clearTimeout(this.userBSearchTimeout);
        
        if (this.userBSearchTerm.length >= 2) {
            this.userBSearchTimeout = setTimeout(() => {
                this.performUserBSearch();
            }, 300);
        } else {
            this.userBSearchResults = [];
        }
    }
    
    selectUserA(event) {
        const userId = event.currentTarget.dataset.id;
        const selectedUser = this.userASearchResults.find(u => u.Id === userId);
        
        if (selectedUser) {
            this.selectedUserA = selectedUser;
            this.userASearchTerm = selectedUser.Name;
            this.showUserAResults = false;
            this.userASearchResults = [];
        }
    }
    
    selectUserB(event) {
        const userId = event.currentTarget.dataset.id;
        const selectedUser = this.userBSearchResults.find(u => u.Id === userId);
        
        if (selectedUser) {
            this.selectedUserB = selectedUser;
            this.userBSearchTerm = selectedUser.Name;
            this.showUserBResults = false;
            this.userBSearchResults = [];
        }
    }
    
    clearUserA() {
        this.selectedUserA = null;
        this.userASearchTerm = '';
        this.userASearchResults = [];
        this.showUserAResults = false;
        
        // Reset comparison results when user is cleared
        this.comparisonResult = null;
        this.comparisonTimestamp = null;
        this.error = null;
        this.activeTabValue = '0';
        // Reset User Information section when clearing user
        this.showUserInformation = false;
    }
    
    clearUserB() {
        this.selectedUserB = null;
        this.userBSearchTerm = '';
        this.userBSearchResults = [];
        this.showUserBResults = false;
        
        // Reset comparison results when user is cleared
        this.comparisonResult = null;
        this.comparisonTimestamp = null;
        this.error = null;
        this.activeTabValue = '0';
        // Reset User Information section when clearing user
        this.showUserInformation = false;
    }
    
    handleCompare() {
        // Input validation
        if (!this.selectedUserA || !this.selectedUserB) {
            this.showToast('Error', 'Please select both users', 'error');
            return;
        }
        
        if (this.selectedUserA.Id === this.selectedUserB.Id) {
            this.showToast('Error', 'Please select two different users', 'error');
            return;
        }
        
        // Validate user IDs
        if (!this.selectedUserA.Id || !this.selectedUserB.Id) {
            this.showToast('Error', 'Invalid user selection', 'error');
            return;
        }
        
        this.performComparison();
    }
    
    handleReset() {
        this.clearUserA();
        this.clearUserB();
        this.comparisonResult = null;
        this.comparisonTimestamp = null;
        this.error = null;
        this.activeTabValue = '0'; // Reset to first tab
        this.permissionCache.clear(); // Clear cache on reset
    }
    
    // ENHANCED: Proper loading states with minimum display time
    // NOTE: Filter handlers collapse User Information section as requested
    handleFilterSourceOnly() {
        this.isFiltering = true;
        this.showUserInformation = false; // Collapse User Information
        const startTime = Date.now();
        
        // Set filter immediately
        this.currentFilter = 'Source User Only';
        
        // Ensure loading state shows for at least 200ms for better UX
        requestAnimationFrame(() => {
            requestAnimationFrame(() => {
                const elapsed = Date.now() - startTime;
                const remainingTime = Math.max(0, 200 - elapsed);
                
                setTimeout(() => {
                    this.switchToBestTab('Source User Only');
                    this.scrollToResults();
                    this.isFiltering = false;
                }, remainingTime);
            });
        });
    }
    
    handleFilterTargetOnly() {
        this.isFiltering = true;
        this.showUserInformation = false; // Collapse User Information
        const startTime = Date.now();
        
        this.currentFilter = 'Target User Only';
        
        requestAnimationFrame(() => {
            requestAnimationFrame(() => {
                const elapsed = Date.now() - startTime;
                const remainingTime = Math.max(0, 200 - elapsed);
                
                setTimeout(() => {
                    this.switchToBestTab('Target User Only');
                    this.scrollToResults();
                    this.isFiltering = false;
                }, remainingTime);
            });
        });
    }
    
    handleFilterCommon() {
        this.isFiltering = true;
        this.showUserInformation = false; // Collapse User Information
        const startTime = Date.now();
        
        this.currentFilter = 'Common';
        
        requestAnimationFrame(() => {
            requestAnimationFrame(() => {
                const elapsed = Date.now() - startTime;
                const remainingTime = Math.max(0, 200 - elapsed);
                
                setTimeout(() => {
                    this.switchToBestTab('Common');
                    this.scrollToResults();
                    this.isFiltering = false;
                }, remainingTime);
            });
        });
    }
    
    handleFilterDifferent() {
        this.isFiltering = true;
        this.showUserInformation = false; // Collapse User Information
        const startTime = Date.now();
        
        this.currentFilter = 'Different';
        
        requestAnimationFrame(() => {
            requestAnimationFrame(() => {
                const elapsed = Date.now() - startTime;
                const remainingTime = Math.max(0, 200 - elapsed);
                
                setTimeout(() => {
                    this.switchToBestTab('Different');
                    this.scrollToResults();
                    this.isFiltering = false;
                }, remainingTime);
            });
        });
    }
    
    // Helper delay function - REMOVED: No longer needed with requestAnimationFrame approach
    
    scrollToResults() {
        // Scroll to the results section smoothly without disrupting User Information section
        const resultsSection = this.template.querySelector('lightning-tabset');
        if (resultsSection) {
            // Use 'nearest' block instead of 'start' to avoid aggressive scrolling
            // This keeps User Information section visible if already in view
            resultsSection.scrollIntoView({ behavior: 'smooth', block: 'nearest', inline: 'nearest' });
        }
    }
    
    switchToBestTab(filterType) {
        // Determine which tab has the most items for this filter
        if (!this.comparisonResult) return;
        
        const statusKey = this.getStatusKey(filterType);
        const counts = {
            'objectPermissions': this.countByStatus(this.comparisonResult.objectPermissions, statusKey),
            'fieldPermissions': this.countByStatus(this.comparisonResult.fieldPermissions, statusKey),
            'systemPermissions': this.countByStatus(this.comparisonResult.systemPermissions, statusKey),
            'userPermissions': this.countByStatus(this.comparisonResult.userPermissions, statusKey),
            'apexAccess': this.countByStatus(this.comparisonResult.apexAccess, statusKey)
        };
        
        // Find tab with most items
        let maxTab = 'objectPermissions';
        let maxCount = 0;
        Object.keys(counts).forEach(tab => {
            if (counts[tab] > maxCount) {
                maxCount = counts[tab];
                maxTab = tab;
            }
        });
        
        // Switch to that tab
        if (maxCount > 0) {
            this.switchToTab(maxTab);
        }
    }
    
    getStatusKey(filterType) {
        const map = {
            'Source User Only': 'userAOnly',
            'Target User Only': 'userBOnly',
            'Common': 'common',
            'Different': 'different'
        };
        return map[filterType] || 'common';
    }
    
    countByStatus(detail, statusKey) {
        if (!detail || !detail[statusKey]) return 0;
        return detail[statusKey].length;
    }
    
    switchToTab(tabName) {
        // Map internal names to tab values
        const tabMap = {
            'objectPermissions': '0',
            'fieldPermissions': '1',
            'systemPermissions': '2',
            'apexAccess': '3',
            'userPermissions': '4'
        };
        
        if (tabMap[tabName] !== undefined) {
            // Update the active tab
            this.activeTabValue = tabMap[tabName];
        }
    }
    
    // REMOVED: No longer needed - children get filter via prop
    
    // API Calls
    async performUserASearch() {
        if (!this.userASearchTerm || this.userASearchTerm.length < 2) {
            this.userASearchResults = [];
            this.showUserAResults = false;
            return;
        }
        
        // OPTIMIZATION: Cancel any pending request for User A
        if (this.activeSearchRequests.has('userA')) {
            // Can't actually cancel server request, but we can ignore the result
            this.activeSearchRequests.set('userA', false);
        }
        
        const requestId = Date.now();
        this.activeSearchRequests.set('userA', requestId);
        
        try {
            const results = await searchUsers({ searchTerm: this.userASearchTerm });
            
            // OPTIMIZATION: Only process if this is still the latest request
            if (this.activeSearchRequests.get('userA') !== requestId) {
                return; // Ignore stale results
            }
            
            this.userASearchResults = results || [];
            this.showUserAResults = this.userASearchResults.length > 0;
            
            if (this.userASearchResults.length === 0) {
                this.showToast('Info', `No users found matching "${this.userASearchTerm}"`, 'info');
            }
        } catch (error) {
            // Only show error if this request is still active
            if (this.activeSearchRequests.get('userA') === requestId) {
                console.error('Error searching users:', error);
                const errorMessage = error.body?.message || 'Failed to search users. Please check your permissions.';
                this.showToast('Error', errorMessage, 'error');
                this.userASearchResults = [];
                this.showUserAResults = false;
            }
        } finally {
            // Clean up if this was the active request
            if (this.activeSearchRequests.get('userA') === requestId) {
                this.activeSearchRequests.delete('userA');
            }
        }
    }
    
    async performUserBSearch() {
        if (!this.userBSearchTerm || this.userBSearchTerm.length < 2) {
            this.userBSearchResults = [];
            this.showUserBResults = false;
            return;
        }
        
        // OPTIMIZATION: Cancel any pending request for User B
        if (this.activeSearchRequests.has('userB')) {
            this.activeSearchRequests.set('userB', false);
        }
        
        const requestId = Date.now();
        this.activeSearchRequests.set('userB', requestId);
        
        try {
            const results = await searchUsers({ searchTerm: this.userBSearchTerm });
            
            // OPTIMIZATION: Only process if this is still the latest request
            if (this.activeSearchRequests.get('userB') !== requestId) {
                return; // Ignore stale results
            }
            
            this.userBSearchResults = results || [];
            this.showUserBResults = this.userBSearchResults.length > 0;
            
            if (this.userBSearchResults.length === 0) {
                this.showToast('Info', `No users found matching "${this.userBSearchTerm}"`, 'info');
            }
        } catch (error) {
            // Only show error if this request is still active
            if (this.activeSearchRequests.get('userB') === requestId) {
                console.error('Error searching users:', error);
                const errorMessage = error.body?.message || 'Failed to search users. Please check your permissions.';
                this.showToast('Error', errorMessage, 'error');
                this.userBSearchResults = [];
                this.showUserBResults = false;
            }
        } finally {
            // Clean up if this was the active request
            if (this.activeSearchRequests.get('userB') === requestId) {
                this.activeSearchRequests.delete('userB');
            }
        }
    }
    
    async performComparison() {
        // OPTIMIZATION: Check cache first for performance
        const cacheKey = `${this.selectedUserA.Id}_${this.selectedUserB.Id}`;
        if (this.permissionCache.has(cacheKey)) {
            this.comparisonResult = this.permissionCache.get(cacheKey);
            this.comparisonTimestamp = new Date().toISOString();
            this.showToast('Success', 'Loaded from cache', 'success');
            return;
        }
        
        this.isLoading = true;
        this.error = null;
        this.loadingMessage = 'Fetching user permissions...';
        
        // OPTIMIZATION: Progress indicators
        const progressTimer1 = setTimeout(() => {
            if (this.isLoading) {
                this.loadingMessage = 'Analyzing permission sets...';
            }
        }, 1500);
        
        const progressTimer2 = setTimeout(() => {
            if (this.isLoading) {
                this.loadingMessage = 'Comparing permissions...';
            }
        }, 3000);
        
        try {
            const startTime = performance.now();
            
            const result = await compareUsers({
                userAId: this.selectedUserA.Id,
                userBId: this.selectedUserB.Id
            });
            
            const endTime = performance.now();
            const duration = ((endTime - startTime) / 1000).toFixed(2);
            
            // OPTIMIZATION: Cache management - limit cache size
            if (this.permissionCache.size >= this.MAX_CACHE_SIZE) {
                // Remove oldest entry (first key)
                const firstKey = this.permissionCache.keys().next().value;
                this.permissionCache.delete(firstKey);
            }
            this.permissionCache.set(cacheKey, result);
            
            this.comparisonResult = result;
            this.comparisonTimestamp = new Date().toISOString();
            
            // Clear progress timers
            clearTimeout(progressTimer1);
            clearTimeout(progressTimer2);
            
            // Show completion message with stats
            const totalDifferences = this.userAOnlyCount + this.userBOnlyCount + this.differentCount;
            this.showToast(
                'Success', 
                `Found ${totalDifferences} differences and ${this.commonCount} common permissions`, 
                'success'
            );
            
        } catch (error) {
            console.error('Error comparing users:', error);
            this.error = error.body?.message || 'Failed to compare user permissions';
            this.showToast('Error', this.error, 'error');
        } finally {
            this.isLoading = false;
            this.loadingMessage = 'Loading...';
        }
    }
    
    // Helper Methods
    flattenComparisonDetail(detail) {
        if (!detail) return [];
        
        const flattened = [];
        
        // Add all categories with defensive checks
        try {
            if (Array.isArray(detail.userAOnly)) {
                flattened.push(...detail.userAOnly);
            }
            if (Array.isArray(detail.userBOnly)) {
                flattened.push(...detail.userBOnly);
            }
            if (Array.isArray(detail.different)) {
                flattened.push(...detail.different);
            }
            if (Array.isArray(detail.common)) {
                flattened.push(...detail.common);
            }
        } catch (error) {
            console.error('Error flattening comparison detail:', error);
        }
        
        return flattened;
    }
    
    countAllUserAOnly() {
        let count = 0;
        if (this.comparisonResult) {
            count += this.countItems(this.comparisonResult.objectPermissions?.userAOnly);
            count += this.countItems(this.comparisonResult.fieldPermissions?.userAOnly);
            count += this.countItems(this.comparisonResult.systemPermissions?.userAOnly);
            count += this.countItems(this.comparisonResult.userPermissions?.userAOnly);
            count += this.countItems(this.comparisonResult.apexAccess?.userAOnly);
            count += this.countItems(this.comparisonResult.tabs?.userAOnly);
            count += this.countItems(this.comparisonResult.recordTypes?.userAOnly);
        }
        return count;
    }
    
    countAllUserBOnly() {
        let count = 0;
        if (this.comparisonResult) {
            count += this.countItems(this.comparisonResult.objectPermissions?.userBOnly);
            count += this.countItems(this.comparisonResult.fieldPermissions?.userBOnly);
            count += this.countItems(this.comparisonResult.systemPermissions?.userBOnly);
            count += this.countItems(this.comparisonResult.userPermissions?.userBOnly);
            count += this.countItems(this.comparisonResult.apexAccess?.userBOnly);
            count += this.countItems(this.comparisonResult.tabs?.userBOnly);
            count += this.countItems(this.comparisonResult.recordTypes?.userBOnly);
        }
        return count;
    }
    
    countAllCommon() {
        let count = 0;
        if (this.comparisonResult) {
            count += this.countItems(this.comparisonResult.objectPermissions?.common);
            count += this.countItems(this.comparisonResult.fieldPermissions?.common);
            count += this.countItems(this.comparisonResult.systemPermissions?.common);
            count += this.countItems(this.comparisonResult.userPermissions?.common);
            count += this.countItems(this.comparisonResult.apexAccess?.common);
            count += this.countItems(this.comparisonResult.tabs?.common);
            count += this.countItems(this.comparisonResult.recordTypes?.common);
        }
        return count;
    }
    
    countAllDifferent() {
        let count = 0;
        if (this.comparisonResult) {
            count += this.countItems(this.comparisonResult.objectPermissions?.different);
            count += this.countItems(this.comparisonResult.fieldPermissions?.different);
            count += this.countItems(this.comparisonResult.systemPermissions?.different);
            count += this.countItems(this.comparisonResult.userPermissions?.different);
            count += this.countItems(this.comparisonResult.apexAccess?.different);
            count += this.countItems(this.comparisonResult.tabs?.different);
            count += this.countItems(this.comparisonResult.recordTypes?.different);
        }
        return count;
    }
    
    countItems(array) {
        return array ? array.length : 0;
    }
    
    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }
    
    handleToggleUserInformation() {
        this.showUserInformation = !this.showUserInformation;
    }
    
    // Helper method to compare user field values and return CSS class
    getFieldComparisonClass(fieldName, userAValue, userBValue) {
        // Normalize values for comparison
        const normalizeValue = (val) => {
            if (val === null || val === undefined || val === '') return null;
            if (typeof val === 'string') return val.trim().toLowerCase();
            if (typeof val === 'boolean') return val;
            if (typeof val === 'object') return JSON.stringify(val);
            return String(val);
        };
        
        const normA = normalizeValue(userAValue);
        const normB = normalizeValue(userBValue);
        
        // Both null/empty - neutral
        if (normA === null && normB === null) {
            return 'detail-value-neutral';
        }
        
        // Values match - green
        if (normA === normB) {
            return 'detail-value-match';
        }
        
        // Values different - red
        return 'detail-value-different';
    }
}