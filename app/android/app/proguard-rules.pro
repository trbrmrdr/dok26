# FitCloud SDK exposes optional AI/chat APIs that reference Artillery CTC classes.
# The app does not call those APIs; keep release shrinking enabled and suppress
# only the missing optional references reported by R8.
-dontwarn com.artillery.ctc.CtHelper$Companion
-dontwarn com.artillery.ctc.CtHelper
-dontwarn com.artillery.ctc.base.AsrSilkyModel
-dontwarn com.artillery.ctc.base.Audio2TextBodyRaw
-dontwarn com.artillery.ctc.base.ChatPictureRequestBody$ChatOverseasPictureParams
-dontwarn com.artillery.ctc.base.ChatPictureRequestBody$ChatPictureParams
-dontwarn com.artillery.ctc.base.ChatPictureRequestBody
-dontwarn com.artillery.ctc.base.ChatRequestBody$Data
-dontwarn com.artillery.ctc.base.ChatRequestBody$DcsData
-dontwarn com.artillery.ctc.base.ChatRequestBody$Messages
-dontwarn com.artillery.ctc.base.ChatRequestBody$Oversea
-dontwarn com.artillery.ctc.base.ChatRequestBody
-dontwarn com.artillery.ctc.base.FunctionType
-dontwarn com.artillery.ctc.base.GPTInternalBody
-dontwarn com.artillery.ctc.base.Text2AudioSilkyBody
-dontwarn com.artillery.ctc.base.Text2AudioSilkyConfig
-dontwarn com.artillery.ctc.interfaces.IChatCallback
-dontwarn com.artillery.ctc.interfaces.IChatPictureCallback
-dontwarn com.artillery.ctc.interfaces.ISimpleCallback

# FitCloud SDK also exposes optional WeChat Pay APIs; health collection does
# not use the payment module.
-dontwarn com.android.mltcode.paycertification.call.VerificationListener
-dontwarn com.android.mltcode.paycertificationapi.IWrite
-dontwarn com.android.mltcode.paycertificationapi.PayCertificationApi
