namespace Origo.Bifrost.Inventory.Test;

using System.Security.AccessControl;

/// <summary>Test caller of #416: the native business user permissions without the writes of one transfer table.</summary>
permissionset 97956 "Inv Stg No Head"
{
    Assignable = true;
    Caption = 'Inventory staged no header', MaxLength = 30;
    IncludedPermissionSets = "D365 BUS FULL ACCESS";
    ExcludedPermissionSets = "Inv Stg Head Wr";
}
