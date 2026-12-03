local _, ns = ...

ns.Callbacks = CreateFromMixins(CallbackRegistryMixin)
ns.Callbacks:OnLoad()
ns.Callbacks:SetUndefinedEventsAllowed(true)
