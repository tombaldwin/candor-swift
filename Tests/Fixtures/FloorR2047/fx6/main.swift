import Foundation
_ = Z1Err.request(reason: .a).z1outer; _ = Z2Err.request(.a).z2outer; _ = Z3Err.request(reason: .a).z3outer; _ = Z4Err.request(reason: .a).z4outer; _ = Z5Err.request(reason: .a).z5outer
_ = zDirect(.a); _ = zDirect2(.request(.a)); _ = zDirect3(.request(.a)); _ = zDirect4(.request(.a)); _ = zDirect5(.request(.a))
