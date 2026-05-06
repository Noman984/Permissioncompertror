/**
 * @description Wrapper classes for permission comparison data structures
 * @author Salesforce Architect
 * @date 2025
 */
public class PermissionWrappers {
    
    /**
     * Main wrapper for all effective permissions of a user
     */
    public class EffectivePermissions {
        @AuraEnabled public Map<String, ObjectPermissionMeta> objectPermissions { get; set; }
        @AuraEnabled public Map<String, FieldPermissionMeta> fieldPermissions { get; set; }
        @AuraEnabled public Map<String, UserPermissionMeta> userPermissions { get; set; }
        @AuraEnabled public Map<String, Boolean> systemPermissions { get; set; }
        @AuraEnabled public Map<String, ApexAccessMeta> apexAccess { get; set; }
        @AuraEnabled public Map<String, TabVisibilityMeta> tabs { get; set; }
        @AuraEnabled public Map<String, RecordTypeMeta> recordTypes { get; set; }
        
        public EffectivePermissions() {
            this.objectPermissions = new Map<String, ObjectPermissionMeta>();
            this.fieldPermissions = new Map<String, FieldPermissionMeta>();
            this.userPermissions = new Map<String, UserPermissionMeta>();
            this.systemPermissions = new Map<String, Boolean>();
            this.apexAccess = new Map<String, ApexAccessMeta>();
            this.tabs = new Map<String, TabVisibilityMeta>();
            this.recordTypes = new Map<String, RecordTypeMeta>();
        }
    }
    
    /**
     * Object-level CRUD permissions
     */
    public class ObjectPermissionMeta {
        @AuraEnabled public String objectName { get; set; }
        @AuraEnabled public Boolean allowRead { get; set; }
        @AuraEnabled public Boolean allowCreate { get; set; }
        @AuraEnabled public Boolean allowEdit { get; set; }
        @AuraEnabled public Boolean allowDelete { get; set; }
        @AuraEnabled public Boolean viewAllRecords { get; set; }
        @AuraEnabled public Boolean modifyAllRecords { get; set; }
        @AuraEnabled public String source { get; set; } // Profile, Permission Set, etc.
        
        public ObjectPermissionMeta() {
            this.allowRead = false;
            this.allowCreate = false;
            this.allowEdit = false;
            this.allowDelete = false;
            this.viewAllRecords = false;
            this.modifyAllRecords = false;
        }
        
        public ObjectPermissionMeta(String objName) {
            this();
            this.objectName = objName;
        }
        
        // Merge permissions (OR logic - most permissive wins)
        public void mergeWith(ObjectPermissionMeta other) {
            this.allowRead = this.allowRead || other.allowRead;
            this.allowCreate = this.allowCreate || other.allowCreate;
            this.allowEdit = this.allowEdit || other.allowEdit;
            this.allowDelete = this.allowDelete || other.allowDelete;
            this.viewAllRecords = this.viewAllRecords || other.viewAllRecords;
            this.modifyAllRecords = this.modifyAllRecords || other.modifyAllRecords;
        }
    }
    
    /**
     * Field-level security permissions
     */
    public class FieldPermissionMeta {
        @AuraEnabled public String objectName { get; set; }
        @AuraEnabled public String fieldName { get; set; }
        @AuraEnabled public String fullFieldName { get; set; }
        @AuraEnabled public Boolean allowRead { get; set; }
        @AuraEnabled public Boolean allowEdit { get; set; }
        @AuraEnabled public String source { get; set; }
        
        public FieldPermissionMeta() {
            this.allowRead = false;
            this.allowEdit = false;
        }
        
        public FieldPermissionMeta(String objName, String fldName) {
            this();
            this.objectName = objName;
            this.fieldName = fldName;
            this.fullFieldName = objName + '.' + fldName;
        }
        
        // Merge permissions (OR logic)
        public void mergeWith(FieldPermissionMeta other) {
            this.allowRead = this.allowRead || other.allowRead;
            this.allowEdit = this.allowEdit || other.allowEdit;
        }
    }
    
    /**
     * System/User permissions (like ModifyAllData, ViewAllData)
     */
    public class UserPermissionMeta {
        @AuraEnabled public String permissionName { get; set; }
        @AuraEnabled public Boolean enabled { get; set; }
        @AuraEnabled public String description { get; set; }
        @AuraEnabled public String source { get; set; }
        
        public UserPermissionMeta() {
            this.enabled = false;
        }
        
        public UserPermissionMeta(String name, Boolean isEnabled) {
            this.permissionName = name;
            this.enabled = isEnabled;
        }
    }
    
    /**
     * Apex class access permissions
     */
    public class ApexAccessMeta {
        @AuraEnabled public String className { get; set; }
        @AuraEnabled public Boolean enabled { get; set; }
        @AuraEnabled public String source { get; set; }
        
        public ApexAccessMeta() {
            this.enabled = false;
        }
        
        public ApexAccessMeta(String name, Boolean isEnabled) {
            this.className = name;
            this.enabled = isEnabled;
        }
    }
    
    /**
     * Tab visibility settings
     */
    public class TabVisibilityMeta {
        @AuraEnabled public String tabName { get; set; }
        @AuraEnabled public String visibility { get; set; } // DefaultOn, DefaultOff, Hidden
        @AuraEnabled public String source { get; set; }
        
        public TabVisibilityMeta() {}
        
        public TabVisibilityMeta(String name, String vis) {
            this.tabName = name;
            this.visibility = vis;
        }
    }
    
    /**
     * Record type access
     */
    public class RecordTypeMeta {
        @AuraEnabled public String objectName { get; set; }
        @AuraEnabled public String recordTypeName { get; set; }
        @AuraEnabled public String fullName { get; set; }
        @AuraEnabled public Boolean visible { get; set; }
        @AuraEnabled public Boolean isDefault { get; set; }
        @AuraEnabled public String source { get; set; }
        
        public RecordTypeMeta() {
            this.visible = false;
            this.isDefault = false;
        }
        
        public RecordTypeMeta(String objName, String rtName) {
            this();
            this.objectName = objName;
            this.recordTypeName = rtName;
            this.fullName = objName + '.' + rtName;
        }
    }
    
    /**
     * Comparison result wrapper
     */
    public class PermissionComparison {
        @AuraEnabled public ComparisonDetail objectPermissions { get; set; }
        @AuraEnabled public ComparisonDetail fieldPermissions { get; set; }
        @AuraEnabled public ComparisonDetail userPermissions { get; set; }
        @AuraEnabled public ComparisonDetail systemPermissions { get; set; }
        @AuraEnabled public ComparisonDetail apexAccess { get; set; }
        @AuraEnabled public ComparisonDetail tabs { get; set; }
        @AuraEnabled public ComparisonDetail recordTypes { get; set; }
        @AuraEnabled public String userAName { get; set; }
        @AuraEnabled public String userBName { get; set; }
        @AuraEnabled public User userADetails { get; set; }
        @AuraEnabled public User userBDetails { get; set; }
        
        public PermissionComparison() {
            this.objectPermissions = new ComparisonDetail();
            this.fieldPermissions = new ComparisonDetail();
            this.userPermissions = new ComparisonDetail();
            this.systemPermissions = new ComparisonDetail();
            this.apexAccess = new ComparisonDetail();
            this.tabs = new ComparisonDetail();
            this.recordTypes = new ComparisonDetail();
        }
    }
    
    /**
     * Detailed comparison for a permission category
     */
    public class ComparisonDetail {
        @AuraEnabled public List<ComparisonItem> userAOnly { get; set; }
        @AuraEnabled public List<ComparisonItem> userBOnly { get; set; }
        @AuraEnabled public List<ComparisonItem> common { get; set; }
        @AuraEnabled public List<ComparisonItem> different { get; set; }
        
        public ComparisonDetail() {
            this.userAOnly = new List<ComparisonItem>();
            this.userBOnly = new List<ComparisonItem>();
            this.common = new List<ComparisonItem>();
            this.different = new List<ComparisonItem>();
        }
    }
    
    /**
     * Individual comparison item for display
     */
    public class ComparisonItem {
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String category { get; set; }
        @AuraEnabled public String userAValue { get; set; }
        @AuraEnabled public String userBValue { get; set; }
        @AuraEnabled public String status { get; set; } // A-only, B-only, Common, Different
        @AuraEnabled public Map<String, Object> details { get; set; }
        
        public ComparisonItem() {
            this.details = new Map<String, Object>();
        }
        
        public ComparisonItem(String itemName, String stat) {
            this();
            this.name = itemName;
            this.status = stat;
        }
    }
    
    /**
     * Profile metadata wrapper
     */
    public class ProfileMeta {
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public Map<String, ObjectPermissionMeta> objectPermissions { get; set; }
        @AuraEnabled public Map<String, FieldPermissionMeta> fieldPermissions { get; set; }
        @AuraEnabled public Map<String, UserPermissionMeta> userPermissions { get; set; }
        @AuraEnabled public Map<String, ApexAccessMeta> apexAccess { get; set; }
        @AuraEnabled public Map<String, TabVisibilityMeta> tabs { get; set; }
        @AuraEnabled public Map<String, RecordTypeMeta> recordTypes { get; set; }
        
        public ProfileMeta() {
            this.objectPermissions = new Map<String, ObjectPermissionMeta>();
            this.fieldPermissions = new Map<String, FieldPermissionMeta>();
            this.userPermissions = new Map<String, UserPermissionMeta>();
            this.apexAccess = new Map<String, ApexAccessMeta>();
            this.tabs = new Map<String, TabVisibilityMeta>();
            this.recordTypes = new Map<String, RecordTypeMeta>();
        }
    }
    
    /**
     * Permission Set metadata wrapper
     */
    public class PermissionSetMeta {
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public Map<String, ObjectPermissionMeta> objectPermissions { get; set; }
        @AuraEnabled public Map<String, FieldPermissionMeta> fieldPermissions { get; set; }
        @AuraEnabled public Map<String, UserPermissionMeta> userPermissions { get; set; }
        @AuraEnabled public Map<String, ApexAccessMeta> apexAccess { get; set; }
        @AuraEnabled public Map<String, TabVisibilityMeta> tabs { get; set; }
        @AuraEnabled public Map<String, RecordTypeMeta> recordTypes { get; set; }
        
        public PermissionSetMeta() {
            this.objectPermissions = new Map<String, ObjectPermissionMeta>();
            this.fieldPermissions = new Map<String, FieldPermissionMeta>();
            this.userPermissions = new Map<String, UserPermissionMeta>();
            this.apexAccess = new Map<String, ApexAccessMeta>();
            this.tabs = new Map<String, TabVisibilityMeta>();
            this.recordTypes = new Map<String, RecordTypeMeta>();
        }
    }
}